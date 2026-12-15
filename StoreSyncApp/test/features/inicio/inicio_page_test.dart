import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/app.dart';
import 'package:storesync_app/core/auth/token_store.dart';
import 'package:storesync_app/features/inicio/data/inicio.dart';

import '../../fakes.dart';
import '../../fixtures.dart';

void main() {
  late FakeApi api;

  Future<ProviderContainer> abrir(WidgetTester t) async {
    final tokens = MemoryTokenStore();
    await tokens.save(const Tokens(access: 'A', refresh: 'R'));
    return pumpApp(t, api: api, tokens: tokens);
  }

  String rota(ProviderContainer c) => c.read(routerProvider).state.uri.toString();

  setUp(() {
    api = FakeApi({
      'GET /api/users/me': (_) => me(),
      'GET /api/dashboard/inicio': (_) => inicioLoja(),
      'GET /api/caixa/aberto': (_) => caixaAberto(),
    });
  });

  test('lê o /dashboard/inicio real das duas variantes', () {
    final loja = Inicio.fromJson(inicioLoja());
    expect(loja.loja!.vendasHoje, 3482.90);
    expect(loja.loja!.ultimasVendas.map((v) => v.nomeCliente), ['Ana Souza', 'Consumidor', 'João Pereira']);
    final vend = Inicio.fromJson(inicioVendedor());
    expect(vend.vendedor!.acabando.first.tag, 'zerado');
    expect(vend.vendedor!.vendasAbertas.single.referencia, '01026');
  });

  testWidgets('Início do dono: vendas, meta, cards e últimas vendas', (t) async {
    await abrir(t);
    expect(find.text('Olá, Marcos'), findsOneWidget);
    expect(find.text('Caixa aberto'), findsOneWidget);
    expect(find.text('3.482,90'), findsOneWidget);
    expect(find.text('↑ 12,4% vs. ontem'), findsOneWidget);
    expect(find.text('Meta do dia R\$ 5.000,00'), findsOneWidget);
    expect(find.text('70%'), findsOneWidget);
    // A barra preenche a fração da meta (3.482,90 de 5.000 ≈ 70%).
    final barra = t.getSize(find.byKey(const Key('meta-barra')));
    final trilho = t.getSize(find.ancestor(of: find.byKey(const Key('meta-barra')), matching: find.byType(Stack)).first);
    expect(barra.height, trilho.height);
    expect(barra.width / trilho.width, closeTo(0.70, 0.01));
    expect(find.text('27'), findsOneWidget);
    expect(find.text('R\$ 128,99'), findsOneWidget);
    expect(find.text('A receber hoje'), findsOneWidget);
    expect(find.text('3 títulos'), findsOneWidget);
    expect(find.text('A pagar vencido'), findsOneWidget);
    expect(find.text('1 título · 2 dias'), findsOneWidget);

    await t.scrollUntilVisible(find.text('Cancelada'), 200);
    expect(find.text('Ana Souza'), findsOneWidget);
    expect(find.text('#01027 · 14:32 · Pix + Dinheiro'), findsOneWidget);
    expect(find.text('Consumidor'), findsOneWidget);
    expect(find.text('#01026 · 14:05 · 2 itens'), findsOneWidget);
    expect(find.text('Aberta'), findsOneWidget);
  });

  testWidgets('sem meta: dono vê o convite para definir', (t) async {
    api.on('GET /api/dashboard/inicio', (_) => inicioLoja(meta: null, delta: null));
    final c = await abrir(t);
    expect(find.textContaining('Meta do dia'), findsNothing);
    expect(find.textContaining('vs. ontem'), findsNothing);
    await t.tap(find.text('Definir meta do dia'));
    await t.pumpAndSettle();
    expect(rota(c), '/config');
  });

  testWidgets('Início do vendedor: minha meta, comissão, abertas e estoque, sem financeiro', (t) async {
    api.on('GET /api/users/me', (_) => meVendedor());
    api.on('GET /api/dashboard/inicio', (_) => inicioVendedor());
    final c = await abrir(t);
    expect(find.text('Olá, Júlia'), findsOneWidget);
    expect(find.text('Minhas vendas hoje'), findsOneWidget);
    expect(find.text('9 vendas'), findsOneWidget);
    expect(find.text('1.284,40'), findsOneWidget);
    expect(find.text('Minha meta do dia R\$ 2.000,00'), findsOneWidget);
    expect(find.text('64%'), findsOneWidget);
    expect(find.text('R\$ 352,10'), findsOneWidget);
    expect(find.text('prévia · 3,5%'), findsOneWidget);
    expect(find.text('Sem estoque'), findsOneWidget);
    expect(find.text('2 un.'), findsOneWidget);
    expect(find.text('A pagar vencido'), findsNothing);

    await t.tap(find.text('Retomar #01026 →'));
    await t.pumpAndSettle();
    expect(rota(c), '/vendas/sale-01026');
  });

  testWidgets('caixa fechado aparece no topo', (t) async {
    api.on('GET /api/caixa/aberto', (_) => const Resp(204));
    await abrir(t);
    expect(find.text('Caixa fechado'), findsOneWidget);
  });

  testWidgets('erro ao carregar mostra tentar novamente', (t) async {
    api.on('GET /api/dashboard/inicio', (_) => Resp(500, problema(500, 'error', 'Falhou.')));
    await abrir(t);
    expect(find.text('Não carregou'), findsOneWidget);
    api.on('GET /api/dashboard/inicio', (_) => inicioLoja());
    await t.tap(find.text('Tentar novamente'));
    await t.pumpAndSettle();
    expect(find.text('3.482,90'), findsOneWidget);
  });

  testWidgets('busca e "Ver todas" navegam', (t) async {
    final c = await abrir(t);
    await t.tap(find.text('Buscar telas, produtos, clientes…'));
    await t.pumpAndSettle();
    expect(rota(c), '/busca');
    c.read(routerProvider).pop();
    await t.pumpAndSettle();

    await t.scrollUntilVisible(find.text('Ver todas'), 200);
    await t.tap(find.text('Ver todas'));
    await t.pumpAndSettle();
    expect(rota(c), '/vendas');
  });

  testWidgets('tocar numa venda abre o detalhe', (t) async {
    final c = await abrir(t);
    await t.scrollUntilVisible(find.text('Ana Souza'), 200);
    await t.tap(find.text('Ana Souza'));
    await t.pumpAndSettle();
    expect(rota(c), '/vendas/sale-01027');
  });
}
