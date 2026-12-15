import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api/api_client.dart';
import 'auth/token_store.dart';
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

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    baseUrl: ref.watch(apiUrlProvider),
    tokens: ref.watch(tokenStoreProvider),
    onSessionExpired: () => ref.read(sessionExpiredProvider.notifier).avisar(),
  );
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
