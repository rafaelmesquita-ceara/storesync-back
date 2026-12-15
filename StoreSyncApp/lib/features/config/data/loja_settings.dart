import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/json.dart';
import '../../../core/providers.dart';

/// Configurações da loja (`/api/settings`): só o Dono altera.
@immutable
class LojaSettings {
  const LojaSettings({this.metaDiaria, this.estoqueBaixo = 0});

  factory LojaSettings.fromJson(Map<String, Object?> j) => LojaSettings(
        metaDiaria: dbl(j['metaDiariaLoja']),
        estoqueBaixo: int0(j['estoqueLimiteBaixo']),
      );

  /// Meta de vendas da loja por dia; nula = sem meta.
  final double? metaDiaria;

  /// Produtos sem mínimo próprio contam como "estoque baixo" de 1 até este valor.
  final int estoqueBaixo;

  Map<String, Object?> toJson() => {'metaDiariaLoja': metaDiaria, 'estoqueLimiteBaixo': estoqueBaixo};
}

final lojaSettingsProvider = FutureProvider.autoDispose<LojaSettings>((ref) async {
  final j = await ref.watch(apiClientProvider).get('/api/settings');
  return LojaSettings.fromJson((j as Map).cast<String, Object?>());
});

Future<LojaSettings> salvarLojaSettings(ApiClient api, LojaSettings s) async {
  final j = await api.put('/api/settings', data: s.toJson());
  return j is Map ? LojaSettings.fromJson(j.cast<String, Object?>()) : s;
}
