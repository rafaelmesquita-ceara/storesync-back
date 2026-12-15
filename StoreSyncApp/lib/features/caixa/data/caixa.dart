import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/session.dart';
import '../../../core/auth/usuario.dart';
import '../../../core/json.dart';
import '../../../core/providers.dart';

/// Caixa (backend `Caixa`). Só o que as telas usam até agora; a F3 completa.
@immutable
class Caixa {
  const Caixa({
    required this.id,
    required this.referencia,
    required this.aberto,
    required this.abertura,
    required this.valorAbertura,
    this.saldoEsperado,
    this.dinheiroLiquido,
  });

  factory Caixa.fromJson(Map<String, Object?> j) => Caixa(
        id: j['caixaId']! as String,
        referencia: (j['referencia'] as String?) ?? '',
        aberto: int0(j['status']) == 1,
        abertura: dataHora(j['dataAbertura']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        valorAbertura: dbl0(j['valorAbertura']),
        saldoEsperado: dbl(j['saldoEsperado']),
        dinheiroLiquido: dbl(j['totalDinheiroLiquido']),
      );

  final String id;
  final String referencia;
  final bool aberto;
  final DateTime abertura;
  final double valorAbertura;

  /// Dinheiro que deve estar na gaveta (abertura + vendas em dinheiro − sangrias + suprimentos).
  final double? saldoEsperado;
  final double? dinheiroLiquido;
}

/// Caixa aberto agora (nulo = fechado). Precisa de Vendas (pelo menos Ver).
final caixaAbertoProvider = FutureProvider<Caixa?>((ref) async {
  final u = ref.watch(usuarioProvider);
  if (u == null || !u.pode(Modulo.vendas)) return null;
  final j = await ref.watch(apiClientProvider).get('/api/caixa/aberto');
  return j is Map ? Caixa.fromJson(j.cast<String, Object?>()) : null;
});
