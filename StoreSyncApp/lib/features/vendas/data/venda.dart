import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/api/paginated.dart';
import '../../../core/json.dart';
import '../../../core/providers.dart';
import '../../clientes/data/cliente_resumo.dart';
import '../../produtos/data/produto_resumo.dart';
import 'venda_resumo.dart';

/// Forma de pagamento ativa no PDV (backend `PaymentMethod`).
@immutable
class FormaPagamento {
  const FormaPagamento({required this.id, required this.nome, required this.tipo, this.ordem = 0, this.ativa = true});

  factory FormaPagamento.fromJson(Map<String, Object?> j) => FormaPagamento(
        id: j['paymentMethodId']! as String,
        nome: (j['name'] as String?) ?? '',
        tipo: int0(j['type']),
        ordem: int0(j['sortOrder']),
        ativa: int0(j['status']) == 1,
      );

  final String id;
  final String nome;

  /// 1 dinheiro, 2 débito, 3 crédito, 4 Pix.
  final int tipo;
  final int ordem;
  final bool ativa;

  bool get dinheiro => tipo == 1;

  /// Sigla do botão: "R$", "Db", "Cr", "Px".
  String get sigla => switch (tipo) {
        1 => 'R\$',
        2 => 'Db',
        3 => 'Cr',
        4 => 'Px',
        _ => nome.isEmpty ? '?' : nome.substring(0, nome.length < 2 ? nome.length : 2),
      };
}

@immutable
class ItemVenda {
  const ItemVenda({
    required this.id,
    required this.produtoId,
    required this.nome,
    required this.preco,
    required this.quantidade,
    required this.desconto,
    required this.acrescimo,
    required this.total,
    this.codigo,
  });

  factory ItemVenda.fromJson(Map<String, Object?> j) {
    final p = (j['product'] as Map?)?.cast<String, Object?>() ?? const {};
    final q = int0(j['quantity']);
    final desc = dbl0(j['discount']);
    final acr = dbl0(j['addition']);
    final total = dbl0(j['totalPrice']);
    // Preço unitário do momento da venda: (total + desconto − acréscimo) / quantidade.
    final unit = q == 0 ? dbl0(p['price']) : (total + desc - acr) / q;
    return ItemVenda(
      id: j['saleItemId']! as String,
      produtoId: (j['productId'] as String?) ?? (p['productId'] as String? ?? ''),
      nome: (p['name'] as String?) ?? 'Produto',
      codigo: p['reference'] as String?,
      preco: unit,
      quantidade: q,
      desconto: desc,
      acrescimo: acr,
      total: total,
    );
  }

  final String id;
  final String produtoId;
  final String nome;
  final String? codigo;
  final double preco;
  final int quantidade;
  final double desconto;
  final double acrescimo;
  final double total;
}

@immutable
class PagamentoVenda {
  const PagamentoVenda({required this.id, required this.formaId, required this.nome, required this.tipo, required this.valor});

  factory PagamentoVenda.fromJson(Map<String, Object?> j) {
    final f = (j['paymentMethod'] as Map?)?.cast<String, Object?>() ?? const {};
    return PagamentoVenda(
      id: j['salePaymentId']! as String,
      formaId: (j['paymentMethodId'] as String?) ?? '',
      nome: (f['name'] as String?) ?? (j['paymentMethodName'] as String?) ?? 'Pagamento',
      tipo: int0(f['type']),
      valor: dbl0(j['amount']),
    );
  }

  final String id;
  final String formaId;
  final String nome;
  final int tipo;
  final double valor;

  bool get dinheiro => tipo == 1;
}

/// Venda com itens e pagamentos (`GET /api/sales/{id}`).
@immutable
class VendaDetalhe {
  const VendaDetalhe({
    required this.id,
    required this.referencia,
    required this.status,
    required this.data,
    required this.funcionarioId,
    required this.desconto,
    required this.acrescimo,
    required this.total,
    required this.troco,
    required this.itens,
    required this.pagamentos,
    this.funcionario,
    this.clienteId,
    this.cliente,
  });

  factory VendaDetalhe.fromJson(Map<String, Object?> j) {
    final emp = (j['employee'] as Map?)?.cast<String, Object?>();
    final cli = (j['client'] as Map?)?.cast<String, Object?>();
    return VendaDetalhe(
      id: j['saleId']! as String,
      referencia: (j['referencia'] as String?) ?? '',
      status: StatusVenda.de(j['status']),
      data: dataHora(j['saleDate']) ?? dataHora(j['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      funcionarioId: (j['employeeId'] as String?) ?? '',
      funcionario: emp?['name'] as String?,
      clienteId: j['clientId'] as String?,
      cliente: cli?['name'] as String?,
      desconto: dbl0(j['discount']),
      acrescimo: dbl0(j['addition']),
      total: dbl0(j['totalAmount']),
      troco: dbl0(j['troco']),
      itens: [for (final i in lista(j['items'])) ItemVenda.fromJson(i)],
      pagamentos: [for (final p in lista(j['payments'])) PagamentoVenda.fromJson(p)],
    );
  }

  final String id;
  final String referencia;
  final StatusVenda status;
  final DateTime data;
  final String funcionarioId;
  final String? funcionario;
  final String? clienteId;

  /// Nome do cliente (o detalhe da API não traz: [VendasApi.porId] completa).
  final String? cliente;
  final double desconto;
  final double acrescimo;
  final double total;
  final double troco;
  final List<ItemVenda> itens;
  final List<PagamentoVenda> pagamentos;

  VendaDetalhe comNomes({String? cliente, String? funcionario}) => VendaDetalhe(
        id: id,
        referencia: referencia,
        status: status,
        data: data,
        funcionarioId: funcionarioId,
        funcionario: funcionario ?? this.funcionario,
        clienteId: clienteId,
        cliente: cliente ?? this.cliente,
        desconto: desconto,
        acrescimo: acrescimo,
        total: total,
        troco: troco,
        itens: itens,
        pagamentos: pagamentos,
      );

  String get nomeCliente => cliente ?? (clienteId == null ? 'Consumidor' : 'Cliente');
  int get quantidadeItens => itens.fold(0, (s, i) => s + i.quantidade);
  double get subtotal => itens.fold(0, (s, i) => s + i.preco * i.quantidade);
  double get descontos => itens.fold<double>(0, (s, i) => s + i.desconto) + desconto;
  double get acrescimos => itens.fold<double>(0, (s, i) => s + i.acrescimo) + acrescimo;
  double get pago => pagamentos.fold(0, (s, p) => s + p.valor);
}

/// Totais do filtro (`/api/sales/summary`): canceladas não entram no total nem no ticket.
@immutable
class ResumoVendas {
  const ResumoVendas({required this.quantidade, required this.total, required this.ticketMedio, required this.canceladas});

  factory ResumoVendas.fromJson(Map<String, Object?> j) => ResumoVendas(
        quantidade: int0(j['count']),
        total: dbl0(j['total']),
        ticketMedio: dbl0(j['ticketMedio']),
        canceladas: int0(j['canceladas']),
      );

  final int quantidade;
  final double total;
  final double ticketMedio;
  final int canceladas;
}

enum PeriodoVendas {
  hoje('Hoje'),
  ontem('Ontem'),
  semana('7 dias'),
  mes('Este mês'),
  todas('Todas as datas');

  const PeriodoVendas(this.rotulo);
  final String rotulo;

  /// (de, até) inclusivos; nulo = sem limite.
  (DateTime?, DateTime?) intervalo(DateTime agora) {
    final hoje = DateTime(agora.year, agora.month, agora.day);
    return switch (this) {
      PeriodoVendas.hoje => (hoje, hoje),
      PeriodoVendas.ontem => (hoje.subtract(const Duration(days: 1)), hoje.subtract(const Duration(days: 1))),
      PeriodoVendas.semana => (hoje.subtract(const Duration(days: 6)), hoje),
      PeriodoVendas.mes => (DateTime(agora.year, agora.month), hoje),
      PeriodoVendas.todas => (null, null),
    };
  }
}

/// Filtro da lista de vendas.
@immutable
class FiltroVendas {
  const FiltroVendas({this.busca = '', this.periodo = PeriodoVendas.hoje, this.status, this.funcionarioId, this.funcionario, this.clienteId});

  final String busca;
  final PeriodoVendas periodo;
  final StatusVenda? status;
  final String? funcionarioId;

  /// Nome do funcionário escolhido (só para o chip).
  final String? funcionario;
  final String? clienteId;

  FiltroVendas copyWith({
    String? busca,
    PeriodoVendas? periodo,
    StatusVenda? status,
    bool limparStatus = false,
    String? funcionarioId,
    String? funcionario,
    bool limparFuncionario = false,
  }) =>
      FiltroVendas(
        busca: busca ?? this.busca,
        periodo: periodo ?? this.periodo,
        status: limparStatus ? null : (status ?? this.status),
        funcionarioId: limparFuncionario ? null : (funcionarioId ?? this.funcionarioId),
        funcionario: limparFuncionario ? null : (funcionario ?? this.funcionario),
        clienteId: clienteId,
      );

  static final _dia = DateFormat('yyyy-MM-dd');

  Map<String, Object> query(DateTime agora) {
    final (de, ate) = periodo.intervalo(agora);
    return {
      if (busca.trim().isNotEmpty) 'search': busca.trim(),
      if (de != null) 'from': _dia.format(de),
      if (ate != null) 'to': _dia.format(ate),
      if (status != null) 'status': status!.codigo,
      'employeeId': ?funcionarioId,
      'clientId': ?clienteId,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is FiltroVendas &&
      other.busca == busca &&
      other.periodo == periodo &&
      other.status == status &&
      other.funcionarioId == funcionarioId &&
      other.clienteId == clienteId;

  @override
  int get hashCode => Object.hash(busca, periodo, status, funcionarioId, clienteId);
}

/// Funcionário para o filtro da lista.
@immutable
class FuncionarioResumo {
  const FuncionarioResumo({required this.id, required this.nome});
  factory FuncionarioResumo.fromJson(Map<String, Object?> j) =>
      FuncionarioResumo(id: j['employeeId']! as String, nome: (j['name'] as String?) ?? '');
  final String id;
  final String nome;
}

/// Chamadas de vendas, itens, pagamentos e do que o PDV consulta.
class VendasApi {
  const VendasApi(this._api);
  final ApiClient _api;

  ApiClient get cliente => _api;

  Future<Paginated<VendaResumo>> listar(FiltroVendas f, DateTime agora, int limit, int offset) async {
    final j = await _api.get('/api/sales', query: {...f.query(agora), 'limit': limit, 'offset': offset}) as Map;
    return Paginated.fromJson(j.cast<String, dynamic>(), (m) => VendaResumo.fromJson(m));
  }

  Future<ResumoVendas> resumo(FiltroVendas f, DateTime agora) async =>
      ResumoVendas.fromJson((await _api.get('/api/sales/summary', query: f.query(agora)) as Map).cast<String, Object?>());

  /// Detalhe; nulo quando a venda não existe no servidor (404).
  Future<VendaDetalhe?> buscar(String id) async {
    try {
      return VendaDetalhe.fromJson((await _api.get('/api/sales/$id') as Map).cast<String, Object?>());
    } on ApiError catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  /// Detalhe com o nome do cliente (o endpoint de venda não o traz).
  Future<VendaDetalhe> porId(String id) async {
    final v = await buscar(id);
    if (v == null) throw ApiError(status: 404, code: 'not_found', message: 'Venda não encontrada.');
    return completar(v);
  }

  /// Busca o nome do cliente, se faltar.
  Future<VendaDetalhe> completar(VendaDetalhe v) async {
    if (v.clienteId == null || v.cliente != null) return v;
    try {
      final c = await _api.get('/api/clients/${v.clienteId}') as Map;
      return v.comNomes(cliente: c['name'] as String?);
    } on ApiError {
      return v;
    }
  }

  Future<void> cancelar(String id) => _api.post('/api/sales/$id/cancel');

  Future<List<FormaPagamento>> formas() async {
    final j = await _api.get('/api/paymentmethods', query: {'limit': 100, 'offset': 0});
    final itens = j is List ? j : (j is Map ? (j['items'] as List? ?? const []) : const []);
    return [
      for (final f in itens.whereType<Map<String, Object?>>()) FormaPagamento.fromJson(f),
    ].where((f) => f.ativa).toList()
      ..sort((a, b) => a.ordem.compareTo(b.ordem));
  }

  Future<List<ProdutoResumo>> produtos(String busca, {int limit = 20}) async {
    final j = await _api.get('/api/products', query: {'search': busca, 'limit': limit, 'offset': 0}) as Map;
    return [for (final p in lista(j['items'])) ProdutoResumo.fromJson(p)];
  }

  Future<List<ClienteResumo>> clientes(String busca, {int limit = 20}) async {
    final j = await _api.get('/api/clients', query: {'search': busca, 'paraVenda': true, 'limit': limit, 'offset': 0}) as Map;
    return [for (final c in lista(j['items'])) ClienteResumo.fromJson(c)];
  }

  Future<List<FuncionarioResumo>> funcionarios() async {
    final j = await _api.get('/api/employees', query: {'limit': 200, 'offset': 0}) as Map;
    return [for (final e in lista(j['items'])) FuncionarioResumo.fromJson(e)];
  }

  Future<int> estoqueLimiteBaixo() async {
    try {
      final j = await _api.get('/api/settings') as Map;
      return int0(j['estoqueLimiteBaixo']);
    } on ApiError {
      return 0;
    }
  }
}

final vendasApiProvider = Provider<VendasApi>((ref) => VendasApi(ref.watch(apiClientProvider)));

final formasPagamentoProvider = FutureProvider.autoDispose<List<FormaPagamento>>((ref) => ref.watch(vendasApiProvider).formas());

final vendaProvider = FutureProvider.autoDispose.family<VendaDetalhe, String>((ref, id) => ref.watch(vendasApiProvider).porId(id));

final limiteEstoqueBaixoProvider = FutureProvider<int>((ref) => ref.watch(vendasApiProvider).estoqueLimiteBaixo());
