import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api/api_client.dart';
import 'auth/token_store.dart';
import 'platform.dart';
import 'prefs/app_prefs.dart';

/// Sobrescrito no `main` com a instância já carregada.
final prefsProvider = Provider<AppPrefs>((ref) => throw UnimplementedError('prefsProvider sem override'));

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

/// Chamado quando o refresh falha; a sessão (F2) escuta e volta ao login.
final sessionExpiredProvider = NotifierProvider<SessionExpired, int>(SessionExpired.new);

class SessionExpired extends Notifier<int> {
  @override
  int build() => 0;
  void avisar() => state++;
}

/// Transporte HTTP; os testes trocam por uma API falsa.
final httpAdapterProvider = Provider<HttpClientAdapter?>((ref) => null);

final apiClientProvider = Provider<ApiClient>((ref) {
  final api = ApiClient(
    baseUrl: ref.watch(apiUrlProvider),
    tokens: ref.watch(tokenStoreProvider),
    onSessionExpired: () => ref.read(sessionExpiredProvider.notifier).avisar(),
  );
  final adapter = ref.watch(httpAdapterProvider);
  if (adapter != null) api.dio.httpClientAdapter = adapter;
  return api;
});

final apiUrlProvider = NotifierProvider<ApiUrl, String>(ApiUrl.new);

class ApiUrl extends Notifier<String> {
  @override
  String build() => ref.watch(prefsProvider).apiUrl;

  Future<void> set(String url) async {
    final prefs = ref.read(prefsProvider);
    await prefs.setApiUrl(url);
    state = prefs.apiUrl;
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(prefsProvider).themeMode;

  Future<void> set(ThemeMode mode) async {
    await ref.read(prefsProvider).setThemeMode(mode);
    state = mode;
  }
}

/// Sem retentativa automática de provider com erro (padrão do Riverpod 3): o app mostra
/// "Tentar novamente" e não repete sozinho uma chamada que falhou (403, 404, validação).
Duration? semRetentativa(int tentativa, Object erro) => null;

/// Relógio do app ("hoje", "aberto há 2 h"). Os testes fixam a data.
final relogioProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Câmera para código de barras (só Android/iOS). Os testes desligam.
final leitorCodigoProvider = Provider<bool>((ref) => Plataforma.temLeitorCodigo);
