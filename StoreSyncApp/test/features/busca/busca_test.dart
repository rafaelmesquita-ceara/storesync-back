import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/app.dart';
import 'package:storesync_app/core/auth/token_store.dart';
import 'package:storesync_app/core/format/busca_texto.dart';

import '../../fakes.dart';
import '../../fixtures.dart';

void main() {
  group('busca_texto', () {
    test('semAcento mantém o tamanho', () {
      expect(semAcento('Ação Çalça É'), 'acao calca e');
      expect(semAcento('Ação').length, 'Ação'.length);
    });

    test('faixas encontra todas as ocorrências, sem acento e sem caixa', () {
      expect(faixasDe('Camiseta básica', 'ca'), [(0, 2), (13, 15)]);
      expect(faixasDe('José Ação', 'acao'), [(5, 9)]);
      expect(faixasDe('Calça', ''), isEmpty);
      expect(faixasDe('Calça', 'xyz'), isEmpty);
    });
  });

  group('Busca global', () {
    late FakeApi api;
    late MemoryTokenStore tokens;

    Future<ProviderContainer> abrirBusca(WidgetTester t) async {
      final c = await pumpApp(t, api: api, tokens: tokens);
      unawaited(c.read(routerProvider).push('/busca'));
      await t.pumpAndSettle();
      return c;
    }

    Future<void> digitar(WidgetTester t, String q) async {
      await t.enterText(find.byType(EditableText), q);
      await t.pump(const Duration(milliseconds: 350));
      await t.pumpAndSettle();
    }

    Finder rico(String s) => find.text(s, findRichText: true);
    String rota(ProviderContainer c) => c.read(routerProvider).state.uri.toString();

    setUp(() async {
      api = FakeApi({
        'GET /api/users/me': (_) => me(),
        'GET /api/dashboard/inicio': (_) => inicioLoja(),
        'GET /api/caixa/aberto': (_) => caixaAberto(),
        'GET /api/search': (_) => buscaCa(),
      });
      tokens = MemoryTokenStore();
      await tokens.save(const Tokens(access: 'A', refresh: 'R'));
    });

    testWidgets('mostra ações, telas, produtos e clientes com o trecho destacado', (t) async {
      await abrirBusca(t);
      await digitar(t, 'ca');

      expect(find.text('AÇÕES'), findsOneWidget);
      expect(rico('Fechar caixa'), findsOneWidget);
      expect(find.text('TELAS'), findsOneWidget);
      expect(rico('Categorias'), findsOneWidget);
      expect(rico('Camiseta básica P'), findsOneWidget);
      expect(find.text('7891000123456 · 12 em estoque'), findsOneWidget);
      expect(find.text('R\$ 49,90'), findsOneWidget);
      expect(find.text('Sem estoque'), findsOneWidget);
      await t.scrollUntilVisible(rico('Camila Duarte'), 200, scrollable: find.byType(Scrollable).last);
      expect(find.text('CLI00042 · (88) 99812-4410'), findsOneWidget);
      expect(find.text('Ativo'), findsOneWidget);

      final q = api.chamadas('GET /api/search').last.queryParameters;
      expect(q['q'], 'ca');
    });

    testWidgets('com 1 letra só procura telas e ações, sem chamar a API', (t) async {
      await abrirBusca(t);
      await digitar(t, 'c');
      expect(api.chamadas('GET /api/search'), isEmpty);
    });

    testWidgets('chip Produtos filtra e pede só produtos', (t) async {
      await abrirBusca(t);
      await digitar(t, 'ca');
      await t.tap(find.text('Produtos').first);
      await t.pumpAndSettle();
      expect(rico('Camila Duarte'), findsNothing);
      expect(find.text('TELAS'), findsNothing);
      expect(api.chamadas('GET /api/search').last.queryParameters['types'], 'products');
    });

    testWidgets('tocar no produto abre o detalhe', (t) async {
      final c = await abrirBusca(t);
      await digitar(t, 'ca');
      await t.tap(rico('Camiseta básica P'));
      await t.pumpAndSettle();
      expect(rota(c), '/produtos/p1');
    });

    testWidgets('vendedor não encontra o que não pode acessar', (t) async {
      api.on('GET /api/users/me', (_) => meVendedor());
      api.on('GET /api/dashboard/inicio', (_) => inicioVendedor());
      await abrirBusca(t);
      await digitar(t, 'usu');
      expect(rico('Usuários e perfis'), findsNothing);
      await digitar(t, 'comis');
      expect(rico('Comissões'), findsNothing);
    });

    testWidgets('sem resultado avisa', (t) async {
      api.on('GET /api/search', (_) => {'query': 'xyz', 'products': <Object>[], 'clients': <Object>[], 'sales': <Object>[]});
      await abrirBusca(t);
      await digitar(t, 'xyzw');
      expect(find.text('Nada encontrado para “xyzw”'), findsOneWidget);
    });

    testWidgets('Cancelar volta', (t) async {
      final c = await abrirBusca(t);
      await t.tap(find.text('Cancelar'));
      await t.pumpAndSettle();
      expect(rota(c), '/');
    });
  });
}
