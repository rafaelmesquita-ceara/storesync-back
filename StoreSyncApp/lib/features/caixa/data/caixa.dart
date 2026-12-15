import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/paginated.dart';
import '../../../core/auth/session.dart';
import '../../../core/auth/usuario.dart';
import '../../../core/format/formatters.dart';
import '../../../core/json.dart';
import '../../../core/json.dart' as json show lista;
import '../../../core/providers.dart';

enum TipoMovimentacao {
  sangria(1, 'Sangria'),
  suprimento(2, 'Suprimento');

  const TipoMovimentacao(this.codigo, this.rotulo);
  final int codigo;
  final String rotulo;
}

/// Sangria (tira dinheiro da gaveta) ou suprimento (coloca).
@immutable
class Movimentacao {
  const Movimentacao({required this.id, required this.tipo, required this.descricao, required this.valor, required this.data});

  factory Movimentacao.fromJson(Map<String, Object?> j) => Movimentacao(
        id: (j['movimentacaoCaixaId'] as String?) ?? '',
        tipo: int0(j['tipo']) == 1 ? TipoMovimentacao.sangria : TipoMovimentacao.suprimento,
        descricao: (j['descricao'] as String?) ?? '',
        valor: dbl0(j['valor']),
        data: dataHora(j['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      );

  final String id;
  final TipoMovimentacao tipo;
  final String descricao;
  final double valor;
  final DateTime data;

  /// Efeito na gaveta: sangria negativa, suprimento positivo.
  double get efeito => tipo == TipoMovimentacao.sangria ? -valor : valor;
}

/// Quanto entrou por forma de pagamento nas vendas finalizadas do caixa.
@immutable
class TotalForma {
  const TotalForma({required this.nome, required this.tipo, required this.total, required this.quantidade});

  factory TotalForma.fromJson(Map<String, Object?> j) => TotalForma(
        nome: (j['name'] as String?) ?? '',
        tipo: int0(j['type']),
        total: dbl0(j['total']),
        quantidade: int0(j['quantidade']),
      );

  final String nome;

  /// 1 dinheiro, 2 débito, 3 crédito, 4 Pix (`PaymentMethodType`).
  final int tipo;
  final double total;
  final int quantidade;

  bool get dinheiro => tipo == 1;
}

/// Caixa (backend `Caixa`). O detalhe (`GET /api/caixa/{id}`) traz vendas e movimentações;
/// a lista e o `/aberto` não.
@immutable
class Caixa {
  const Caixa({
    required this.id,
    required this.referencia,
    required this.aberto,
    required this.abertura,
    required this.valorAbertura,
    this.fechamento,
    this.valorFechamento,
    this.totalVendasApi = 0,
    this.totalSangriasApi = 0,
    this.totalSuprimentosApi = 0,
    this.faltante,
    this.sobra,
    this.saldoEsperado,
    this.dinheiroLiquido,
    this.formas = const [],
    this.movimentacoes = const [],
    this.temMovimentacoes = false,
    this.vendas,
    this.observacao,
  });

  factory Caixa.fromJson(Map<String, Object?> j) {
    final movs = j['movimentacoes'];
    final vendas = j['vendas'];
    return Caixa(
      id: j['caixaId']! as String,
      referencia: (j['referencia'] as String?) ?? '',
      aberto: int0(j['status']) == 1,
      abertura: dataHora(j['dataAbertura']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      fechamento: dataHora(j['dataFechamento']),
      valorAbertura: dbl0(j['valorAbertura']),
      valorFechamento: dbl(j['valorFechamento']),
      totalVendasApi: dbl0(j['totalVendas']),
      totalSangriasApi: dbl0(j['totalSangrias']),
      totalSuprimentosApi: dbl0(j['totalSuprimentos']),
      faltante: dbl(j['valorFaltante']),
      sobra: dbl(j['valorSobra']),
      saldoEsperado: dbl(j['saldoEsperado']),
      dinheiroLiquido: dbl(j['totalDinheiroLiquido']),
      formas: [for (final f in lista(j['totaisPorFormaPagamento'])) TotalForma.fromJson(f)]
        ..sort((a, b) => b.total.compareTo(a.total)),
      movimentacoes: [for (final m in lista(movs)) Movimentacao.fromJson(m)]..sort((a, b) => b.data.compareTo(a.data)),
      temMovimentacoes: movs is List,
      vendas: vendas is List
          ? [
              for (final v in lista(vendas))
                if (int0(v['status']) == 2) dbl0(v['totalAmount']),
            ]
          : null,
      observacao: switch (j['observacaoFechamento']) {
        final String s when s.trim().isNotEmpty => s.trim(),
        _ => null,
      },
    );
  }

  final String id;
  final String referencia;
  final bool aberto;
  final DateTime abertura;
  final DateTime? fechamento;
  final double valorAbertura;

  /// Dinheiro contado no fechamento.
  final double? valorFechamento;
  final double totalVendasApi;
  final double totalSangriasApi;
  final double totalSuprimentosApi;
  final double? faltante;
  final double? sobra;

  /// Dinheiro que deve estar na gaveta (abertura + vendas em dinheiro + suprimentos − sangrias).
  final double? saldoEsperado;

  /// Vendas em dinheiro, já descontado o troco.
  final double? dinheiroLiquido;
  final List<TotalForma> formas;

  /// Mais recente primeiro.
  final List<Movimentacao> movimentacoes;
  final bool temMovimentacoes;

  /// Total de cada venda finalizada (só no detalhe).
  final List<double>? vendas;
  final String? observacao;

  /// Com o caixa aberto os totais da tabela ficam zerados: as movimentações são a fonte.
  double get sangrias => temMovimentacoes
      ? movimentacoes.where((m) => m.tipo == TipoMovimentacao.sangria).fold(0, (s, m) => s + m.valor)
      : totalSangriasApi;

  double get suprimentos => temMovimentacoes
      ? movimentacoes.where((m) => m.tipo == TipoMovimentacao.suprimento).fold(0, (s, m) => s + m.valor)
      : totalSuprimentosApi;

  int? get quantidadeVendas => vendas?.length;
  double get totalVendas => vendas == null ? totalVendasApi : vendas!.fold(0, (s, v) => s + v);

  /// Pix e cartões: o sistema confere sozinho, não passam pela gaveta.
  double get pixECartoes => formas.where((f) => !f.dinheiro).fold(0, (s, f) => s + f.total);

  /// Sobra − falta do fechamento (nulo com o caixa aberto).
  double? get diferenca {
    if (aberto) return null;
    if (faltante != null || sobra != null) return (sobra ?? 0) - (faltante ?? 0);
    if (valorFechamento != null && saldoEsperado != null) return valorFechamento! - saldoEsperado!;
    return 0;
  }

  /// "Caixa de hoje", "Caixa de ontem", "Caixa de 12/12".
  String titulo({DateTime? agora}) => 'Caixa de ${diaRelativo(abertura, agora: agora)}';

  /// "08:12 – agora" ou "08:03 – 19:02".
  String get periodo => '${Fmt.hora(abertura)} – ${fechamento == null ? 'agora' : Fmt.hora(fechamento!)}';
}

/// "hoje", "ontem" ou dd/MM.
String diaRelativo(DateTime d, {DateTime? agora}) => switch (Fmt.dataRelativa(d, agora: agora)) {
      'Hoje' => 'hoje',
      'Ontem' => 'ontem',
      final s => s,
    };

/// "9 h 35 min", "17 min", "2 h".
String tempoAberto(DateTime desde, {DateTime? agora}) {
  final m = (agora ?? DateTime.now()).difference(desde).inMinutes.clamp(0, 1 << 30);
  final h = m ~/ 60, r = m % 60;
  if (h == 0) return '$r min';
  return r == 0 ? '$h h' : '$h h $r min';
}

/// Contado × esperado: verde = bateu, vermelho = falta, âmbar = sobra.
enum SituacaoDiferenca {
  bateu('Bateu certinho'),
  falta('Falta na gaveta'),
  sobra('Sobra na gaveta');

  const SituacaoDiferenca(this.rotulo);
  final String rotulo;

  static SituacaoDiferenca de(double d) => d.abs() < 0.005 ? bateu : (d < 0 ? falta : sobra);
}

/// Resumo da lista (`/api/caixa/summary`): diferenças = sobras − faltas.
@immutable
class ResumoCaixas {
  const ResumoCaixas({required this.quantidade, required this.totalVendas, required this.diferencas});

  factory ResumoCaixas.fromJson(Map<String, Object?> j) =>
      ResumoCaixas(quantidade: int0(j['count']), totalVendas: dbl0(j['totalVendas']), diferencas: dbl0(j['diferencas']));

  final int quantidade;
  final double totalVendas;
  final double diferencas;
}

enum StatusFiltroCaixa { todos, aberto, comDiferenca }

/// Filtro da lista: mês de abertura (nulo = todos) e status.
@immutable
class FiltroCaixas {
  const FiltroCaixas({this.mes, this.status = StatusFiltroCaixa.todos});

  final DateTime? mes;
  final StatusFiltroCaixa status;

  FiltroCaixas copyWith({DateTime? mes, StatusFiltroCaixa? status}) =>
      FiltroCaixas(mes: mes ?? this.mes, status: status ?? this.status);

  static final _dia = DateFormat('yyyy-MM-dd');

  Map<String, Object> query() => {
        if (mes != null) ...{
          'from': _dia.format(DateTime(mes!.year, mes!.month)),
          'to': _dia.format(DateTime(mes!.year, mes!.month + 1, 0)),
        },
        if (status == StatusFiltroCaixa.aberto) 'status': 1,
        if (status == StatusFiltroCaixa.comDiferenca) 'comDiferenca': true,
      };

  @override
  bool operator ==(Object other) => other is FiltroCaixas && other.mes == mes && other.status == status;

  @override
  int get hashCode => Object.hash(mes, status);
}

/// Chamadas de `/api/caixa`.
class CaixaApi {
  const CaixaApi(this._api);
  final ApiClient _api;

  Future<Caixa?> aberto() async {
    final j = await _api.get('/api/caixa/aberto');
    return j is Map ? Caixa.fromJson(j.cast<String, Object?>()) : null;
  }

  Future<Caixa> porId(String id) async => Caixa.fromJson((await _api.get('/api/caixa/$id') as Map).cast<String, Object?>());

  Future<Paginated<Caixa>> lista(FiltroCaixas f, int limit, int offset) async {
    final j = await _api.get('/api/caixa', query: {...f.query(), 'limit': limit, 'offset': offset}) as Map;
    return Paginated.fromJson(j.cast<String, dynamic>(), (m) => Caixa.fromJson(m));
  }

  Future<ResumoCaixas> resumo(FiltroCaixas f) async =>
      ResumoCaixas.fromJson((await _api.get('/api/caixa/summary', query: f.query()) as Map).cast<String, Object?>());

  /// Último caixa fechado (para sugerir o valor inicial).
  Future<Caixa?> ultimoFechado() async {
    final p = await _api.get('/api/caixa', query: {'status': 2, 'limit': 1, 'offset': 0}) as Map;
    final itens = json.lista(p['items']);
    return itens.isEmpty ? null : Caixa.fromJson(itens.first);
  }

  Future<void> abrir(double valorAbertura) => _api.post('/api/caixa', data: {'valorAbertura': valorAbertura});

  Future<void> fechar(String id, {required double valorFechamento, String? observacao}) => _api.post(
        '/api/caixa/$id/fechar',
        data: {'valorFechamento': valorFechamento, 'observacao': ?observacao},
      );

  Future<void> movimentar(String id, {required TipoMovimentacao tipo, required String descricao, required double valor}) =>
      _api.post('/api/caixa/$id/movimentacao', data: {'tipo': tipo.codigo, 'descricao': descricao, 'valor': valor});

  Future<({List<int> bytes, String? fileName})> relatorioPdf(String id) => _api.download('/api/caixa/$id/report/pdf');
}

final caixaApiProvider = Provider<CaixaApi>((ref) => CaixaApi(ref.watch(apiClientProvider)));

/// Caixa aberto agora (nulo = fechado), sem movimentações. Precisa de Vendas (pelo menos Ver):
/// o Menu e o PDV usam.
final caixaAbertoProvider = FutureProvider<Caixa?>((ref) async {
  final u = ref.watch(usuarioProvider);
  if (u == null || !u.pode(Modulo.vendas)) return null;
  return ref.watch(caixaApiProvider).aberto();
});

/// Caixa aberto com vendas e movimentações (tela "Caixa atual").
final caixaAtualProvider = FutureProvider.autoDispose<Caixa?>((ref) async {
  final api = ref.watch(caixaApiProvider);
  final aberto = await ref.watch(caixaAbertoProvider.future);
  return aberto == null ? null : api.porId(aberto.id);
});

final caixaPorIdProvider = FutureProvider.autoDispose.family<Caixa, String>((ref, id) => ref.watch(caixaApiProvider).porId(id));

/// Depois de abrir, fechar ou movimentar: Menu, Início e telas do caixa relêem.
void caixaMudou(WidgetRef ref) {
  ref.invalidate(caixaAbertoProvider);
  ref.invalidate(caixaAtualProvider);
}
