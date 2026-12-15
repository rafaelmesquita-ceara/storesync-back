import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:storesync_app/app.dart';
import 'package:storesync_app/app/shell.dart';
import 'package:storesync_app/core/auth/session.dart';
import 'package:storesync_app/core/auth/token_store.dart';
import 'package:storesync_app/core/providers.dart';

import '../../fakes.dart';
import '../../fixtures.dart';

Future<void> preencher(WidgetTester t, String usuario, String senha) async {
  await t.enterText(campo('login-usuario'), usuario);
  await t.enterText(campo('login-senha'), senha);
  await t.pump();
}

Finder campo(String key) => find.descendant(of: find.byKey(Key(key)), matching: find.byType(EditableText));

void main() {
  late FakeApi api;

  setUp(() {
    api = FakeApi({
      'POST /api/users/login': (_) => loginOk(),
      'GET /api/users/me': (_) => me(),
      'GET /api/dashboard/inicio': (_) => inicioLoja(),
      'GET /api/caixa/aberto': (_) => caixaAberto(),
    });
  });

  String rota(WidgetTester t, ProviderContainer c) => c.read(routerProvider).state.uri.toString();

  testWidgets('sem sessão abre no login', (t) async {
    await pumpApp(t, api: api);
    expect(find.text('Entrar'), findsOneWidget);
    expect(find.byType(SsBottomBar), findsNothing);
  });

  testWidgets('entrar leva ao Início com a barra', (t) async {
    final c = await pumpApp(t, api: api);
    await preencher(t, 'marcos', 'segredo123');
    await t.tap(find.text('Entrar'));
    await t.pumpAndSettle();

    expect(c.read(sessaoProvider), isA<SessaoAtiva>());
    expect(rota(t, c), '/');
    expect(find.byType(SsBottomBar), findsOneWidget);
  });

  testWidgets('Entrar fica desabilitado sem usuário e senha', (t) async {
    await pumpApp(t, api: api);
    await t.tap(find.text('Entrar'));
    await t.pumpAndSettle();
    expect(api.chamadas('POST /api/users/login'), isEmpty);
  });

  testWidgets('senha errada mostra o erro no campo', (t) async {
    api.on('POST /api/users/login', (_) => Resp(401, problema(401, 'unauthorized', 'Login ou senha inválidos.')));
    await pumpApp(t, api: api);
    await preencher(t, 'marcos', 'errada');
    await t.tap(find.text('Entrar'));
    await t.pumpAndSettle();
    expect(find.text('Usuário ou senha inválidos.'), findsOneWidget);
  });

  testWidgets('usuário inativo vê a mensagem do servidor', (t) async {
    api.on('POST /api/users/login',
        (_) => Resp(403, problema(403, 'user_inactive', 'Usuário inativo. Fale com o administrador.')));
    await pumpApp(t, api: api);
    await preencher(t, 'marcos', 'segredo123');
    await t.tap(find.text('Entrar'));
    await t.pumpAndSettle();
    expect(find.text('Usuário inativo. Fale com o administrador.'), findsOneWidget);
  });

  testWidgets('servidor fora do ar explica e oferece alterar servidor', (t) async {
    api.on('POST /api/users/login', (_) => const SemRede());
    await pumpApp(t, api: api);
    await preencher(t, 'marcos', 'segredo123');
    await t.tap(find.text('Entrar'));
    await t.pumpAndSettle();
    expect(find.textContaining('Não foi possível falar com o servidor'), findsOneWidget);
    expect(find.text('alterar servidor'), findsOneWidget);
  });

  testWidgets('preenche o último login usado', (t) async {
    await pumpApp(t, api: api, prefs: {'ss_ultimo_login': 'julia'});
    expect(find.text('julia'), findsOneWidget);
  });

  testWidgets('com tokens guardados entra direto', (t) async {
    final tokens = MemoryTokenStore();
    await tokens.save(const Tokens(access: 'A', refresh: 'R'));
    final c = await pumpApp(t, api: api, tokens: tokens);
    expect(rota(t, c), '/');
    expect(find.byType(SsBottomBar), findsOneWidget);
  });

  testWidgets('sem conexão ao abrir mostra tentar novamente', (t) async {
    final tokens = MemoryTokenStore();
    await tokens.save(const Tokens(access: 'A', refresh: 'R'));
    api.on('GET /api/users/me', (_) => const SemRede());
    await pumpApp(t, api: api, tokens: tokens);
    expect(find.text('Sem conexão com o servidor'), findsOneWidget);

    api.on('GET /api/users/me', (_) => me());
    await t.tap(find.text('Tentar novamente'));
    await t.pumpAndSettle();
    expect(find.byType(SsBottomBar), findsOneWidget);
  });

  testWidgets('vendedor vê Estoque e não entra no financeiro', (t) async {
    final tokens = MemoryTokenStore();
    await tokens.save(const Tokens(access: 'A', refresh: 'R'));
    api.on('GET /api/users/me', (_) => meVendedor());
    api.on('GET /api/dashboard/inicio', (_) => inicioVendedor());
    final c = await pumpApp(t, api: api, tokens: tokens);
    expect(find.descendant(of: find.byType(SsBottomBar), matching: find.text('Estoque')), findsOneWidget);

    c.read(routerProvider).go('/financeiro');
    await t.pumpAndSettle();
    expect(rota(t, c), '/');
  });

  testWidgets('sessão expirada volta ao login com aviso', (t) async {
    final tokens = MemoryTokenStore();
    await tokens.save(const Tokens(access: 'A', refresh: 'R'));
    final c = await pumpApp(t, api: api, tokens: tokens);
    c.read(sessionExpiredProvider.notifier).avisar();
    await t.pumpAndSettle();
    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('Sua sessão expirou. Entre novamente.'), findsOneWidget);
  });
}
