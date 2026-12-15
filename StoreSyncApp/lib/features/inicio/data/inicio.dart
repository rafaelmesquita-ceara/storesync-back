import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/session.dart';
import '../../../core/json.dart';
import '../../../core/providers.dart';
import '../../vendas/data/venda_resumo.dart';

/// Linha curta de lista do backend (`DashboardListItem`): estoque acabando, destaques…
@immutable
class ItemCurto {
  const ItemCurto({required this.titulo, this.legenda, this.valor, this.valorTexto, this.tag, this.id});

  factory ItemCurto.fromJson(Map<String, Object?> j) => ItemCurto(
        titulo: (j['title'] as String?) ?? '',
        legenda: j['caption'] as String?,
        valor: dbl(j['value']),
        valorTexto: j['valueText'] as String?,
        tag: j['tag'] as String?,
        id: j['id'] as String?,
      );

  final String titulo;
  final String? legenda;
  final double? valor;
  final String? valorTexto;

  /// "zerado", "baixo" ou nulo.
  final String? tag;
  final String? id;
}

@immutable
class InicioLoja {
  const InicioLoja({
    required this.vendasHoje,
    required this.vendas,
    required this.ticketMedio,
    required this.itens,
    required this.aReceberHoje,
    required this.aReceberHojeQtd,
    required this.aPagarVencido,
    required this.aPagarVencidoQtd,
    required this.ultimasVendas,
    this.delta,
    this.meta,
    this.aPagarVencidoDias,
  });

  factory InicioLoja.fromJson(Map<String, Object?> j) => InicioLoja(
        vendasHoje: dbl0(j['vendasHoje']),
        delta: dbl(j['deltaPercent']),
        meta: dbl(j['meta']),
        vendas: int0(j['vendas']),
        ticketMedio: dbl0(j['ticketMedio']),
        itens: int0(j['itens']),
        aReceberHoje: dbl0(j['aReceberHoje']),
        aReceberHojeQtd: int0(j['aReceberHojeCount']),
        aPagarVencido: dbl0(j['aPagarVencido']),
        aPagarVencidoQtd: int0(j['aPagarVencidoCount']),
        aPagarVencidoDias: (j['aPagarVencidoDias'] as num?)?.toInt(),
        ultimasVendas: lista(j['ultimasVendas']).map(VendaResumo.fromJson).toList(),
      );

  final double vendasHoje;

  /// Variação % vs. ontem no mesmo horário; nula quando ontem foi zero.
  final double? delta;

  /// Meta diária da loja; nula = sem meta.
  final double? meta;
  final int vendas;
  final double ticketMedio;
  final int itens;
  final double aReceberHoje;
  final int aReceberHojeQtd;
  final double aPagarVencido;
  final int aPagarVencidoQtd;
  final int? aPagarVencidoDias;
  final List<VendaResumo> ultimasVendas;
}

@immutable
class InicioVendedor {
  const InicioVendedor({
    required this.vendasHoje,
    required this.totalHoje,
    required this.comissaoTaxa,
    required this.comissaoPrevia,
    required this.vendasAbertas,
    required this.acabando,
    this.meta,
  });

  factory InicioVendedor.fromJson(Map<String, Object?> j) => InicioVendedor(
        vendasHoje: int0(j['vendasHoje']),
        totalHoje: dbl0(j['totalHoje']),
        meta: dbl(j['meta']),
        comissaoTaxa: dbl0(j['comissaoTaxa']),
        comissaoPrevia: dbl0(j['comissaoPrevia']),
        vendasAbertas: lista(j['vendasAbertas']).map(VendaResumo.fromJson).toList(),
        acabando: lista(j['acabandoNoEstoque']).map(ItemCurto.fromJson).toList(),
      );

  final int vendasHoje;
  final double totalHoje;
  final double? meta;
  final double comissaoTaxa;
  final double comissaoPrevia;
  final List<VendaResumo> vendasAbertas;
  final List<ItemCurto> acabando;
}

/// Tela Início: "loja" (quem vê o financeiro) ou "vendedor".
@immutable
class Inicio {
  const Inicio({required this.tipo, this.loja, this.vendedor});

  factory Inicio.fromJson(Map<String, Object?> j) {
    final l = j['loja'] as Map<String, Object?>?;
    final v = j['vendedor'] as Map<String, Object?>?;
    return Inicio(
      tipo: (j['tipo'] as String?) ?? 'vendedor',
      loja: l == null ? null : InicioLoja.fromJson(l),
      vendedor: v == null ? null : InicioVendedor.fromJson(v),
    );
  }

  final String tipo;
  final InicioLoja? loja;
  final InicioVendedor? vendedor;
}

final inicioProvider = FutureProvider.autoDispose<Inicio>((ref) async {
  ref.watch(usuarioProvider);
  final j = await ref.watch(apiClientProvider).get('/api/dashboard/inicio');
  return Inicio.fromJson((j as Map).cast<String, Object?>());
});
