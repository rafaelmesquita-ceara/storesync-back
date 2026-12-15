import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/app.dart';
import 'package:storesync_app/core/auth/session.dart';
import 'package:storesync_app/core/auth/token_store.dart';
import 'package:storesync_app/ui/ui.dart';

import '../../fakes.dart';
import '../../fixtures.dart';

void main() {
  late FakeApi api;
  late MemoryTokenStore tokens;

  Future<ProviderContainer> abrirMenu(WidgetTester t) async {
    final c = await pumpApp(t, api: api, tokens: tokens);
    c.read(routerProvider).go('/menu');
    await t.pumpAndSettle();
    return c;
  }

  String rota(ProviderContainer c) => c.read(routerProvider).state.uri.toString();

  setUp(() async {
    api = FakeApi({
      'GET /api/users/me': (_) => me(),
      'GET /api/dashboard/inicio': (_) => inicioLoja(),
      'GET /api/caixa/aberto': (_) => caixaAberto(),
      'POST /api/users/logout': (_) => const Resp(204),
    });
    tokens = MemoryTokenStore();
    await tokens.save(const Tokens(access: 'A', refresh: 'R'));
  });

  testWidgets('dono: cartão do usuário, caixa e todos os módulos', (t) async {
    await abrirMenu(t);
    expect(find.text('Marcos Andrade'), findsOneWidget);
    expect(find.text('Dono'), findsOneWidget);
    expect(find.text('Caixa aberto · 08:12'), findsOneWidget);
    expect(find.text('R\$ 1.120,00 em dinheiro'), findsOneWidget);
    expect(find.text('Fechar caixa'), findsOneWidget);
    for (final m in ['Produtos', 'Categorias', 'Clientes', 'Funcionários', 'Formas de pagto.', 'Dashboards']) {
      expect(find.text(m), findsOneWidget, reason: m);
    }
    await t.scrollUntilVisible(find.text('Configurações'), 200);
    expect(find.text('Comissões'), findsOneWidget);
    expect(find.text('Usuários e perfis'), findsOneWidget);
    expect(find.text('ADMIN'), findsOneWidget);
  });

  testWidgets('vendedor: módulos sem acesso somem', (t) async {
    api.on('GET /api/users/me', (_) => meVendedor());
    api.on('GET /api/dashboard/inicio', (_) => inicioVendedor());
    await abrirMenu(t);
    expect(find.text('Júlia Lima'), findsOneWidget);
    expect(find.text('Vendedor'), findsOneWidget);
    expect(find.text('Produtos'), findsOneWidget);
    expect(find.text('Dashboards'), findsNothing);
    await t.scrollUntilVisible(find.text('Configurações'), 200);
    expect(find.text('Comissões'), findsNothing);
    expect(find.text('Usuários e perfis'), findsNothing);
  });

  testWidgets('sem Tudo no caixa, "Fechar caixa" tem cadeado e explica', (t) async {
    api.on('GET /api/users/me', (_) => meVendedor());
    api.on('GET /api/dashboard/inicio', (_) => inicioVendedor());
    final c = await abrirMenu(t);
    await t.tap(find.text('Fechar caixa'));
    await t.pumpAndSettle();
    expect(find.text('Sem permissão'), findsOneWidget);
    expect(find.textContaining('Caixa'), findsWidgets);
    expect(rota(c), '/menu');
  });

  testWidgets('caixa fechado oferece abrir', (t) async {
    api.on('GET /api/caixa/aberto', (_) => const Resp(204));
    final c = await abrirMenu(t);
    expect(find.text('Caixa fechado'), findsOneWidget);
    await t.tap(find.text('Abrir caixa'));
    await t.pumpAndSettle();
    expect(rota(c), '/caixa/abrir');
  });

  testWidgets('navega para cadastros, configurações e busca', (t) async {
    final c = await abrirMenu(t);
    await t.tap(find.text('Clientes'));
    await t.pumpAndSettle();
    expect(rota(c), '/clientes');
    c.read(routerProvider).pop();
    await t.pumpAndSettle();

    await t.tap(find.byWidgetPredicate((w) => w is SsIconButton && w.label == 'Buscar'));
    await t.pumpAndSettle();
    expect(rota(c), '/busca');
    c.read(routerProvider).pop();
    await t.pumpAndSettle();

    await t.scrollUntilVisible(find.text('Configurações'), 200);
    await t.tap(find.text('Configurações'));
    await t.pumpAndSettle();
    expect(rota(c), '/config');
  });

  testWidgets('Sair encerra a sessão e volta ao login', (t) async {
    final c = await abrirMenu(t);
    await t.tap(find.text('Sair'));
    await t.pumpAndSettle();
    expect(c.read(sessaoProvider), isA<SemSessao>());
    expect(api.chamadas('POST /api/users/logout'), hasLength(1));
    expect(find.text('Entrar'), findsOneWidget);
  });
}
