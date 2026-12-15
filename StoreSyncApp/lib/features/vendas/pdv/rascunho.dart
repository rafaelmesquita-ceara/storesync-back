import 'package:flutter/foundation.dart';

import '../../../core/format/formatters.dart';
import '../../../core/json.dart';
import '../data/venda.dart';

/// Item do carrinho. Guarda nome, preço e estoque do momento em que entrou.
@immutable
class ItemRascunho {
  const ItemRascunho({
    required this.id,
    required this.produtoId,
    required this.nome,
    required this.preco,
    required this.estoque,
    required this.quantidade,
    this.codigo,
    this.desconto = 0,
    this.acrescimo = 0,
  });

  factory ItemRascunho.fromJson(Map<String, Object?> j) => ItemRascunho(
        id: j['id']! as String,
        produtoId: j['produtoId']! as String,
        nome: (j['nome'] as String?) ?? '',
        codigo: j['codigo'] as String?,
        preco: dbl0(j['preco']),
        estoque: int0(j['estoque']),
        quantidade: int0(j['quantidade']),
        desconto: dbl0(j['desconto']),
        acrescimo: dbl0(j['acrescimo']),
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'produtoId': produtoId,
        'nome': nome,
        'codigo': codigo,
        'preco': preco,
        'estoque': estoque,
        'quantidade': quantidade,
        'desconto': desconto,
        'acrescimo': acrescimo,
      };

  final String id;
  final String produtoId;
  final String nome;
  final String? codigo;
  final double preco;
  final int estoque;
  final int quantidade;
  final double desconto;
  final double acrescimo;

  double get bruto => preco * quantidade;
  double get total => bruto - desconto + acrescimo;
  bool get noMaximo => quantidade >= estoque;

  ItemRascunho copyWith({int? quantidade, double? desconto, double? acrescimo, int? estoque}) => ItemRascunho(
        id: id,
        produtoId: produtoId,
        nome: nome,
        codigo: codigo,
        preco: preco,
        estoque: estoque ?? this.estoque,
        quantidade: quantidade ?? this.quantidade,
        desconto: desconto ?? this.desconto,
        acrescimo: acrescimo ?? this.acrescimo,
      );
}

@immutable
class PagamentoRascunho {
  const PagamentoRascunho({required this.id, required this.formaId, required this.nome, required this.tipo, required this.valor});

  factory PagamentoRascunho.fromJson(Map<String, Object?> j) => PagamentoRascunho(
        id: j['id']! as String,
        formaId: j['formaId']! as String,
        nome: (j['nome'] as String?) ?? '',
        tipo: int0(j['tipo']),
        valor: dbl0(j['valor']),
      );

  Map<String, Object?> toJson() => {'id': id, 'formaId': formaId, 'nome': nome, 'tipo': tipo, 'valor': valor};

  final String id;
  final String formaId;
  final String nome;
  final int tipo;
  final double valor;

  bool get dinheiro => tipo == 1;

  FormaPagamento get forma => FormaPagamento(id: formaId, nome: nome, tipo: tipo);
}

@immutable
class ClienteRascunho {
  const ClienteRascunho({required this.id, required this.nome});
  factory ClienteRascunho.fromJson(Map<String, Object?> j) => ClienteRascunho(id: j['id']! as String, nome: (j['nome'] as String?) ?? '');
  Map<String, Object?> toJson() => {'id': id, 'nome': nome};
  final String id;
  final String nome;
}

/// Venda em andamento, guardada no aparelho a cada mudança (HANDOFF §6.2).
///
/// Os ids (venda, itens, pagamentos) nascem aqui: o finalizador envia com eles e uma nova
/// tentativa reconhece o que já chegou ao servidor.
@immutable
class RascunhoVenda {
  const RascunhoVenda({
    required this.id,
    required this.funcionarioId,
    required this.criadaEm,
    this.funcionarioNome,
    this.cliente,
    this.desconto = 0,
    this.acrescimo = 0,
    this.itens = const [],
    this.pagamentos = const [],
    this.referencia,
  });

  factory RascunhoVenda.fromJson(Map<String, Object?> j) => RascunhoVenda(
        id: j['id']! as String,
        funcionarioId: j['funcionarioId']! as String,
        funcionarioNome: j['funcionarioNome'] as String?,
        criadaEm: dataHora(j['criadaEm']) ?? DateTime.now(),
        cliente: j['cliente'] is Map ? ClienteRascunho.fromJson((j['cliente']! as Map).cast<String, Object?>()) : null,
        desconto: dbl0(j['desconto']),
        acrescimo: dbl0(j['acrescimo']),
        itens: [for (final i in lista(j['itens'])) ItemRascunho.fromJson(i)],
        pagamentos: [for (final p in lista(j['pagamentos'])) PagamentoRascunho.fromJson(p)],
        referencia: j['referencia'] as String?,
      );

  /// Retomar uma venda Aberta do servidor.
  factory RascunhoVenda.deVenda(VendaDetalhe v, {required Map<String, int> estoques}) => RascunhoVenda(
        id: v.id,
        funcionarioId: v.funcionarioId,
        funcionarioNome: v.funcionario,
        criadaEm: v.data,
        referencia: v.referencia,
        cliente: v.clienteId == null ? null : ClienteRascunho(id: v.clienteId!, nome: v.cliente ?? 'Cliente'),
        desconto: v.desconto,
        acrescimo: v.acrescimo,
        itens: [
          for (final i in v.itens)
            ItemRascunho(
              id: i.id,
              produtoId: i.produtoId,
              nome: i.nome,
              codigo: i.codigo,
              preco: i.preco,
              estoque: estoques[i.produtoId] ?? i.quantidade,
              quantidade: i.quantidade,
              desconto: i.desconto,
              acrescimo: i.acrescimo,
            ),
        ],
        pagamentos: [
          for (final p in v.pagamentos) PagamentoRascunho(id: p.id, formaId: p.formaId, nome: p.nome, tipo: p.tipo, valor: p.valor),
        ],
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'funcionarioId': funcionarioId,
        'funcionarioNome': funcionarioNome,
        'criadaEm': criadaEm.toIso8601String(),
        'cliente': cliente?.toJson(),
        'desconto': desconto,
        'acrescimo': acrescimo,
        'itens': [for (final i in itens) i.toJson()],
        'pagamentos': [for (final p in pagamentos) p.toJson()],
        'referencia': referencia,
      };

  final String id;
  final String funcionarioId;
  final String? funcionarioNome;
  final DateTime criadaEm;
  final ClienteRascunho? cliente;

  /// Desconto e acréscimo gerais (além dos de cada item).
  final double desconto;
  final double acrescimo;
  final List<ItemRascunho> itens;
  final List<PagamentoRascunho> pagamentos;

  /// Número dado pelo servidor quando a venda chegou lá.
  final String? referencia;

  RascunhoVenda copyWith({
    ClienteRascunho? cliente,
    bool limparCliente = false,
    double? desconto,
    double? acrescimo,
    List<ItemRascunho>? itens,
    List<PagamentoRascunho>? pagamentos,
    String? referencia,
  }) =>
      RascunhoVenda(
        id: id,
        funcionarioId: funcionarioId,
        funcionarioNome: funcionarioNome,
        criadaEm: criadaEm,
        cliente: limparCliente ? null : (cliente ?? this.cliente),
        desconto: desconto ?? this.desconto,
        acrescimo: acrescimo ?? this.acrescimo,
        itens: itens ?? this.itens,
        pagamentos: pagamentos ?? this.pagamentos,
        referencia: referencia ?? this.referencia,
      );

  int get quantidadeItens => itens.fold(0, (s, i) => s + i.quantidade);
  double get subtotal => itens.fold(0, (s, i) => s + i.bruto);
  double get descontos => itens.fold<double>(0, (s, i) => s + i.desconto) + desconto;
  double get acrescimos => itens.fold<double>(0, (s, i) => s + i.acrescimo) + acrescimo;
  double get total => _r(subtotal - descontos + acrescimos).clamp(0, double.infinity);
  double get pago => _r(pagamentos.fold(0, (s, p) => s + p.valor));
  double get pagoEmDinheiro => _r(pagamentos.where((p) => p.dinheiro).fold(0, (s, p) => s + p.valor));
  double get falta => _r(total - pago).clamp(0, double.infinity);
  double get troco => _r(pago - total).clamp(0, double.infinity);

  /// Pago passou do total sem dinheiro suficiente para virar troco.
  bool get trocoSemDinheiro => troco > pagoEmDinheiro + 0.005;

  bool get vazio => itens.isEmpty;
  bool get podeFinalizar => itens.isNotEmpty && falta < 0.005 && !trocoSemDinheiro;

  ItemRascunho? itemDoProduto(String produtoId) {
    for (final i in itens) {
      if (i.produtoId == produtoId) return i;
    }
    return null;
  }
}

double _r(double v) => (v * 100).roundToDouble() / 100;

/// Valida um pagamento antes de lançar: só dinheiro pode passar do que falta.
String? validarPagamento(RascunhoVenda r, FormaPagamento forma, double? valor) {
  if (valor == null || valor <= 0) return 'Informe o valor.';
  if (!forma.dinheiro && valor > r.falta + 0.005) {
    return 'Só dinheiro gera troco. Falta ${Fmt.moeda(r.falta)}.';
  }
  return null;
}
