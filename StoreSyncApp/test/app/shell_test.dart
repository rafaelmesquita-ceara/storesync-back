import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:storesync_app/app/router.dart';
import 'package:storesync_app/app/shell.dart';
import 'package:storesync_app/core/providers.dart';
import 'package:storesync_app/theme/ss_theme.dart';

import '../fakes.dart';

Future<GoRouter> abrir(WidgetTester t, {String inicio = '/', bool vendedor = false}) async {
  final router = criarRouter(initialLocation: inicio, vendedor: () => vendedor);
  t.view.physicalSize = const Size(420, 880) * t.view.devicePixelRatio;
  addTearDown(t.view.resetPhysicalSize);
  // Sem sessão: as telas reais (Início) ficam vazias; aqui só importa a navegação.
  await t.pumpWidget(ProviderScope(
    retry: semRetentativa,
    overrides: await overridesDeTeste(api: FakeApi()),
    child: MaterialApp.router(theme: SsTheme.dark(), routerConfig: router),
  ));
  await t.pumpAndSettle();
  return router;
}

/// Rota do topo (inclui as empilhadas com push).
String rota(GoRouter r) => r.state.uri.toString();

void main() {
  testWidgets('barra inferior com Início, Vendas, Vender, Financeiro e Menu', (t) async {
    await abrir(t);
    final barra = find.byType(SsBottomBar);
    for (final rotulo in ['Início', 'Vendas', 'Vender', 'Financeiro', 'Menu']) {
      expect(
        find.descendant(of: barra, matching: find.text(rotulo)),
        findsOneWidget,
        reason: rotulo,
      );
    }
  });

  testWidgets('vendedor vê Estoque no lugar de Financeiro', (t) async {
    await abrir(t, vendedor: true);
    final barra = find.byType(SsBottomBar);
    expect(find.descendant(of: barra, matching: find.text('Estoque')), findsOneWidget);
    expect(find.descendant(of: barra, matching: find.text('Financeiro')), findsNothing);
  });

  testWidgets('trocar de aba muda a rota', (t) async {
    final r = await abrir(t);
    await t.tap(find.descendant(of: find.byType(SsBottomBar), matching: find.text('Vendas')));
    await t.pumpAndSettle();
    expect(rota(r), '/vendas');
    await t.tap(find.descendant(of: find.byType(SsBottomBar), matching: find.text('Menu')));
    await t.pumpAndSettle();
    expect(rota(r), '/menu');
  });

  testWidgets('Vender abre o PDV em tela cheia, sem a barra', (t) async {
    final r = await abrir(t);
    await t.tap(find.bySemanticsLabel('Vender: nova venda'));
    await t.pumpAndSettle();
    expect(rota(r), '/vendas/nova');
    expect(find.byType(SsBottomBar), findsNothing);
  });

  testWidgets('detalhe abre por cima da barra e volta', (t) async {
    final r = await abrir(t, inicio: '/vendas');
    unawaited(r.push('/vendas/123'));
    await t.pumpAndSettle();
    expect(find.byType(SsBottomBar), findsNothing);
    await t.tap(find.bySemanticsLabel('Voltar'));
    await t.pumpAndSettle();
    expect(rota(r), '/vendas');
    expect(find.byType(SsBottomBar), findsOneWidget);
  });

  testWidgets('rota desconhecida mostra página não encontrada e volta ao Início', (t) async {
    final r = await abrir(t, inicio: '/nao-existe');
    expect(find.text('Página não encontrada'), findsWidgets);
    await t.tap(find.text('Ir para o Início'));
    await t.pumpAndSettle();
    expect(rota(r), '/');
  });

  test('todas as rotas do HANDOFF existem', () {
    final router = criarRouter(initialLocation: '/', vendedor: () => false);
    const rotas = [
      '/login',
      '/',
      '/vendas',
      '/vendas/nova',
      '/vendas/nova/pagamento',
      '/vendas/abc',
      '/financeiro',
      '/financeiro/titulos/novo',
      '/financeiro/titulos/abc',
      '/financeiro/exportar',
      '/caixa',
      '/caixa/atual',
      '/caixa/atual/fechar',
      '/caixa/abrir',
      '/caixa/abc',
      '/produtos',
      '/produtos/novo',
      '/produtos/abc',
      '/produtos/abc/editar',
      '/categorias',
      '/clientes',
      '/clientes/novo',
      '/clientes/abc',
      '/clientes/abc/editar',
      '/funcionarios',
      '/funcionarios/abc',
      '/formas-pagamento',
      '/comissoes',
      '/comissoes/nova',
      '/comissoes/abc',
      '/usuarios',
      '/usuarios/abc',
      '/perfis',
      '/dashboards',
      '/menu',
      '/config',
      '/config/senha',
      '/busca',
    ];
    for (final r in rotas) {
      expect(router.configuration.findMatch(Uri.parse(r)).isNotEmpty, isTrue, reason: r);
    }
  });
}
