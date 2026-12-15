import 'package:flutter/foundation.dart';

import '../../../core/json.dart';

/// Status da venda (backend `SaleStatus`).
enum StatusVenda {
  aberta(1, 'Aberta'),
  finalizada(2, 'Finalizada'),
  cancelada(3, 'Cancelada');

  const StatusVenda(this.codigo, this.rotulo);
  final int codigo;
  final String rotulo;

  static StatusVenda de(Object? v) => values.firstWhere((s) => s.codigo == int0(v), orElse: () => aberta);
}

/// Venda como aparece em listas (Início, busca, lista de vendas).
@immutable
class VendaResumo {
  const VendaResumo({
    required this.id,
    required this.referencia,
    required this.total,
    required this.status,
    required this.data,
    this.clienteId,
    this.cliente,
    this.funcionario,
    this.itens,
    this.formas,
  });

  factory VendaResumo.fromJson(Map<String, Object?> j) {
    final cli = j['client'] as Map<String, Object?>?;
    final emp = j['employee'] as Map<String, Object?>?;
    return VendaResumo(
      id: j['saleId']! as String,
      referencia: (j['referencia'] as String?) ?? '',
      total: dbl0(j['totalAmount']),
      status: StatusVenda.de(j['status']),
      data: dataHora(j['saleDate']) ?? dataHora(j['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      clienteId: j['clientId'] as String?,
      cliente: cli?['name'] as String?,
      funcionario: emp?['name'] as String?,
      itens: (j['itemsCount'] as num?)?.toInt(),
      formas: j['paymentMethodsLabel'] as String?,
    );
  }

  final String id;
  final String referencia;
  final double total;
  final StatusVenda status;
  final DateTime data;
  final String? clienteId;

  /// Nome do cliente; sem cliente = "Consumidor".
  final String? cliente;
  final String? funcionario;
  final int? itens;

  /// Formas usadas ("Pix + Dinheiro"); vazio na venda aberta.
  final String? formas;

  String get nomeCliente => cliente ?? 'Consumidor';

  /// "2 itens" / "1 item".
  String? get itensTexto => itens == null ? null : (itens == 1 ? '1 item' : '$itens itens');
}
