import 'package:flutter/foundation.dart';

import '../../../core/json.dart';
import '../../../ui/ui.dart';

/// Status do cliente (backend `ClientStatus`).
enum StatusCliente {
  ativo(1, 'Ativo', SsTone.success),
  inativo(2, 'Inativo', SsTone.neutral),
  bloqueado(3, 'Bloqueado', SsTone.danger);

  const StatusCliente(this.codigo, this.rotulo, this.tom);
  final int codigo;
  final String rotulo;
  final SsTone tom;

  static StatusCliente de(Object? v) => values.firstWhere((s) => s.codigo == int0(v), orElse: () => ativo);
}

/// Cliente como aparece em listas e na busca. A F5 completa o cadastro.
@immutable
class ClienteResumo {
  const ClienteResumo({required this.id, required this.nome, required this.status, this.codigo, this.telefone, this.documento});

  factory ClienteResumo.fromJson(Map<String, Object?> j) => ClienteResumo(
        id: j['clientId']! as String,
        nome: (j['name'] as String?) ?? '',
        codigo: j['reference'] as String?,
        telefone: j['phone'] as String?,
        documento: j['cpfCnpj'] as String?,
        status: StatusCliente.de(j['status']),
      );

  final String id;
  final String nome;
  final String? codigo;
  final String? telefone;
  final String? documento;
  final StatusCliente status;
}
