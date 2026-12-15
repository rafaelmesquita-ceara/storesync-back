import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferências do aparelho: tema e endereço da API.
class AppPrefs {
  AppPrefs(this._p, {String? padraoApi}) : _padraoApi = padraoApi ?? apiPadrao;

  final SharedPreferences _p;
  final String _padraoApi;

  SharedPreferences get raw => _p;

  static const _kTheme = 'ss_theme';
  static const _kApi = 'ss_api_url';
  static const _kLembrar = 'ss_lembrar';
  static const _kUltimoLogin = 'ss_ultimo_login';

  static String get apiPadrao => apiPadraoPara(defaultTargetPlatform, web: kIsWeb);

  /// Emulador Android: 10.0.2.2 é o computador. Windows e web: a própria máquina.
  static String apiPadraoPara(TargetPlatform plataforma, {required bool web}) =>
      !web && plataforma == TargetPlatform.android ? 'http://10.0.2.2:5269' : 'http://localhost:5269';

  ThemeMode get themeMode => switch (_p.getString(_kTheme)) {
        'light' => ThemeMode.light,
        'system' => ThemeMode.system,
        _ => ThemeMode.dark,
      };

  Future<void> setThemeMode(ThemeMode m) => _p.setString(_kTheme, m.name);

  String get apiUrl => _p.getString(_kApi) ?? _padraoApi;

  Future<void> setApiUrl(String url) async {
    final n = normalizarUrl(url);
    if (n == null) {
      await _p.remove(_kApi);
    } else {
      await _p.setString(_kApi, n);
    }
  }

  /// "Lembrar acesso" no login: sem ele, a sessão não sobrevive a fechar o app.
  bool get lembrarAcesso => _p.getBool(_kLembrar) ?? true;
  Future<void> setLembrarAcesso(bool v) => _p.setBool(_kLembrar, v);

  /// Último login usado (preenche o campo Usuário).
  String? get ultimoLogin => _p.getString(_kUltimoLogin);
  Future<void> setUltimoLogin(String login) => _p.setString(_kUltimoLogin, login);

  static String? normalizarUrl(String url) {
    var u = url.trim();
    if (u.isEmpty) return null;
    if (!u.startsWith(RegExp(r'https?://'))) u = 'http://$u';
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }
}
