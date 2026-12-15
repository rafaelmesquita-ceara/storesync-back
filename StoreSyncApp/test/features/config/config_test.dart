import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/app.dart';
import 'package:storesync_app/core/auth/session.dart';
import 'package:storesync_app/core/auth/token_store.dart';
import 'package:storesync_app/core/providers.dart';

import '../../fakes.dart';
import '../../fixtures.dart';

/// Rolagem da própria tela (os campos de texto também têm Scrollable dentro).
Finder tela() => find.descendant(of: find.byKey(const Key('config-lista')), matching: find.byType(Scrollable)).first;

Finder campo(String key) => find.descendant(of: find.byKey(Key(key)), matching: find.byType(EditableText));

void main() {
  late FakeApi api;
  late MemoryTokenStore tokens;

  Future<ProviderContainer> abrir(WidgetTester t, String rota) async {
    final c = await pumpApp(t, api: api, tokens: tokens);
    unawaited(c.read(routerProvider).push(rota));
    await t.pumpAndSettle();
    return c;
  }

  String rota(ProviderContainer c) => c.read(routerProvider).state.uri.toString();

  setUp(() async {
    api = FakeApi({
      'GET /api/users/me': (_) => me(),
      'GET /api/dashboard/inicio': (_) => inicioLoja(),
      'GET /api/caixa/aberto': (_) => caixaAberto(),
      'GET /health': (_) => {'status': 'Healthy'},
      'GET /api/settings': (_) => {'metaDiariaLoja': 5000, 'estoqueLimiteBaixo': 3},
      'PUT /api/settings': (o) => o.data,
      'POST /api/users/logout': (_) => const Resp(204),
      'POST /api/users/change-password': (_) => const Resp(204),
    });
    tokens = MemoryTokenStore();
    await tokens.save(const Tokens(access: 'A', refresh: 'R'));
  });

  group('Configurações', () {
    testWidgets('tema: escolher Claro muda o app e fica salvo', (t) async {
      final c = await abrir(t, '/config');
      await t.tap(find.text('Claro'));
      await t.pumpAndSettle();
      expect(c.read(themeModeProvider), ThemeMode.light);
      expect(c.read(prefsProvider).themeMode, ThemeMode.light);
    });

    testWidgets('servidor: mostra o endereço e o status da conexão', (t) async {
      await abrir(t, '/config');
      expect(find.text('http://api'), findsOneWidget);
      expect(find.text('Conectado'), findsOneWidget);
    });

    testWidgets('trocar de servidor logado pede confirmação e encerra a sessão', (t) async {
      final c = await abrir(t, '/config');
      await t.enterText(campo('servidor-url'), 'http://outro:5269');
      await t.tap(find.text('Testar conexão'));
      await t.pumpAndSettle();
      expect(find.text('Trocar de servidor?'), findsOneWidget);
      await t.tap(find.text('Trocar e sair'));
      await t.pumpAndSettle();
      expect(c.read(apiUrlProvider), 'http://outro:5269');
      expect(c.read(sessaoProvider), isA<SemSessao>());
    });

    testWidgets('servidor fora do ar não é salvo', (t) async {
      final c = await abrir(t, '/config');
      api.on('GET /health', (_) => const SemRede());
      await t.enterText(campo('servidor-url'), 'http://errado');
      await t.tap(find.text('Testar conexão'));
      await t.pumpAndSettle();
      expect(find.text('Sem conexão'), findsOneWidget);
      expect(c.read(apiUrlProvider), 'http://api');
    });

    testWidgets('dono edita a meta da loja e o estoque baixo padrão', (t) async {
      await abrir(t, '/config');
      await t.scrollUntilVisible(find.text('Salvar dados da loja'), 200, scrollable: tela());
      expect(find.text('5.000,00'), findsOneWidget);
      await t.enterText(campo('loja-estoque'), '5');
      await t.pump();
      await t.tap(find.text('Salvar dados da loja'));
      await t.pumpAndSettle();
      final corpo = api.chamadas('PUT /api/settings').single.data as Map;
      expect(corpo, {'metaDiariaLoja': 5000.0, 'estoqueLimiteBaixo': 5});
      expect(find.text('Dados da loja salvos.'), findsOneWidget);
    });

    testWidgets('quem não é dono não vê a seção Loja', (t) async {
      api.on('GET /api/users/me', (_) => meVendedor());
      api.on('GET /api/dashboard/inicio', (_) => inicioVendedor());
      await abrir(t, '/config');
      expect(find.text('LOJA'), findsNothing);
      expect(api.chamadas('GET /api/settings'), isEmpty);
    });

    testWidgets('conta: conectado como, senha e sair', (t) async {
      final c = await abrir(t, '/config');
      await t.scrollUntilVisible(find.text('Sair da conta'), 200, scrollable: tela());
      expect(find.text('marcos · Dono'), findsOneWidget);
      await t.tap(find.text('Alterar minha senha'));
      await t.pumpAndSettle();
      expect(rota(c), '/config/senha');
      c.read(routerProvider).pop();
      await t.pumpAndSettle();

      await t.scrollUntilVisible(find.text('Sair da conta'), 200, scrollable: tela());
      await t.tap(find.text('Sair da conta'));
      await t.pumpAndSettle();
      expect(find.text('Entrar'), findsOneWidget);
    });
  });

  group('Alterar minha senha', () {
    Future<void> preencher(WidgetTester t, String atual, String nova, String repetir) async {
      await t.enterText(campo('senha-atual'), atual);
      await t.enterText(campo('senha-nova'), nova);
      await t.enterText(campo('senha-repetir'), repetir);
      await t.pump();
    }

    bool habilitado(WidgetTester t) {
      final b = t.widget<FilledButton>(find.ancestor(of: find.text('Salvar nova senha'), matching: find.byType(FilledButton)));
      return b.onPressed != null;
    }

    testWidgets('regras ao vivo e botão só com tudo certo', (t) async {
      await abrir(t, '/config/senha');
      await preencher(t, 'antiga123', 'Loja2026centro', 'Loja2026centr');
      expect(find.text('As senhas não são iguais.'), findsOneWidget);
      expect(habilitado(t), isFalse);

      await t.enterText(campo('senha-repetir'), 'Loja2026centro');
      await t.pump();
      expect(find.text('As senhas não são iguais.'), findsNothing);
      expect(habilitado(t), isTrue);

      await t.enterText(campo('senha-nova'), 'semnumero');
      await t.pump();
      expect(habilitado(t), isFalse);
    });

    testWidgets('salva e volta com aviso', (t) async {
      final c = await abrir(t, '/config/senha');
      await preencher(t, 'antiga123', 'Loja2026centro', 'Loja2026centro');
      await t.tap(find.text('Salvar nova senha'));
      await t.pumpAndSettle();
      expect(api.chamadas('POST /api/users/change-password').single.data,
          {'oldPassword': 'antiga123', 'newPassword': 'Loja2026centro', 'confirmPassword': 'Loja2026centro'});
      expect(find.text('Senha alterada.'), findsOneWidget);
      expect(rota(c), isNot('/config/senha'));
    });

    testWidgets('senha atual errada aparece no campo', (t) async {
      api.on('POST /api/users/change-password',
          (_) => Resp(400, problema(400, 'validation', 'Senha antiga inválida.', field: 'oldPassword')));
      await abrir(t, '/config/senha');
      await preencher(t, 'errada123', 'Loja2026centro', 'Loja2026centro');
      await t.tap(find.text('Salvar nova senha'));
      await t.pumpAndSettle();
      expect(find.text('Senha atual incorreta.'), findsOneWidget);
    });
  });
}
