import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:storesync_app/core/prefs/app_prefs.dart';

void main() {
  Future<AppPrefs> prefs([Map<String, Object> inicial = const {}]) async {
    SharedPreferences.setMockInitialValues(inicial);
    return AppPrefs(await SharedPreferences.getInstance(), padraoApi: 'http://10.0.2.2:5269');
  }

  test('padrões: tema escuro e URL do emulador', () async {
    final p = await prefs();
    expect(p.themeMode, ThemeMode.dark);
    expect(p.apiUrl, 'http://10.0.2.2:5269');
  });

  test('guarda tema e URL', () async {
    final p = await prefs();
    await p.setThemeMode(ThemeMode.system);
    await p.setApiUrl('  http://192.168.0.10:5269/  ');

    expect(p.themeMode, ThemeMode.system);
    expect(p.apiUrl, 'http://192.168.0.10:5269');
  });

  test('normaliza a URL: sem esquema vira http e tira a barra final', () {
    expect(AppPrefs.normalizarUrl('loja.com.br/'), 'http://loja.com.br');
    expect(AppPrefs.normalizarUrl('https://loja.com.br'), 'https://loja.com.br');
    expect(AppPrefs.normalizarUrl('   '), isNull);
  });

  test('API padrão: 10.0.2.2 no Android, localhost no resto', () {
    expect(AppPrefs.apiPadraoPara(TargetPlatform.android, web: false), 'http://10.0.2.2:5269');
    expect(AppPrefs.apiPadraoPara(TargetPlatform.windows, web: false), 'http://localhost:5269');
    expect(AppPrefs.apiPadraoPara(TargetPlatform.android, web: true), 'http://localhost:5269');
  });

  test('valor salvo inválido volta ao padrão', () async {
    final p = await prefs({'ss_theme': 'roxo'});
    expect(p.themeMode, ThemeMode.dark);
  });
}
