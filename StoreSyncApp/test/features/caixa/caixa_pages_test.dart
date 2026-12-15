import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/app.dart';
import 'package:storesync_app/core/auth/token_store.dart';
import 'package:storesync_app/core/providers.dart';
import 'package:storesync_app/core/share.dart';

import '../../fakes.dart';
import '../../fixtures.dart';

const idAberto = '3b025575-8752-41fb-84a9-9ea3fd733640';
const idFechado = 'b1170cc8-4272-4ef2-92a6-94367e236cb0';

void main() {
  late FakeApi api;
  late MemoryTokenStore tokens;

  Future<ProviderContainer> abrir(WidgetTester t, String rota, {List<Override> overrides = const []}) async {
    final c = await pumpApp(t, api: api, tokens: tokens, overrides: [
      relogioProvider.overrideWithValue(() => DateTime(2026, 12, 14, 17, 47)),
      ...overrides,
    ]);
    unawaited(c.read(routerProvider).push(rota));
    await t.pumpAndSettle();
    return c;
  }

  String rota(ProviderContainer c) => c.read(routerProvider).state.uri.toString();

  Map<String, Object?> corpo(RequestOptions o) =>
      ((o.data is String ? jsonDecode(o.data as String) : o.data) as Map).cast<String, Object?>();

  Future<void> digitar(WidgetTester t, Finder f, String texto) async {
    await t.enterText(f, texto);
    await t.pump();
  }

  setUp(() async {
    api = FakeApi({
      'GET /api/users/me': (_) => me(),
      'GET /api/dashboard/inicio': (_) => inicioLoja(),
      'GET /api/caixa/aberto': (_) => caixaAberto(),
      'GET /api/caixa/$idAberto': (_) => caixaAtual(),
      'GET /api/caixa/$idFechado': (_) => caixaFechado(),
    });
    tokens = MemoryTokenStore();
    await tokens.save(const Tokens(access: 'A', refresh: 'R'));
  });

  group('caixa atual', () {
    testWidgets('mostra o dinheiro esperado, a composição, as formas e as movimentações', (t) async {
      await abrir(t, '/caixa/atual');
      expect(find.text('Caixa de hoje'), findsOneWidget);
      expect(find.text('Aberto hoje às 08:12'), findsOneWidget);
      expect(find.text('Dinheiro esperado na gaveta'), findsOneWidget);
      expect(find.text('R\$ 1.120,00'), findsOneWidget);
      expect(find.text('200,00'), findsWidgets);
      expect(find.text('+1.040,00'), findsOneWidget);
      expect(find.text('+100,00'), findsWidgets);
      expect(find.text('−220,00'), findsWidgets);
      expect(find.text('2 vendas · R\$ 3.482,90'), findsOneWidget);
      expect(find.text('1.612,90'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Abertura'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Depósito no banco'), findsOneWidget);
      expect(find.text('Moedas para troco'), findsOneWidget);
      expect(find.text('Sangria / suprimento'), findsOneWidget);
      expect(find.text('Fechar caixa'), findsOneWidget);
    });

    testWidgets('sem caixa aberto oferece abrir', (t) async {
      api.on('GET /api/caixa/aberto', (_) => const Resp(204));
      api.on('GET /api/caixa', (_) => pagina([]));
      final c = await abrir(t, '/caixa/atual');
      expect(find.text('Nenhum caixa aberto'), findsOneWidget);
      await t.tap(find.text('Abrir caixa'));
      await t.pumpAndSettle();
      expect(rota(c), '/caixa/abrir');
    });

    testWidgets('sem Tudo no caixa, fechar e movimentar explicam o bloqueio', (t) async {
      api.on('GET /api/users/me', (_) => meVendedor());
      api.on('GET /api/dashboard/inicio', (_) => inicioVendedor());
      await abrir(t, '/caixa/atual');
      await t.tap(find.text('Fechar caixa'));
      await t.pumpAndSettle();
      expect(find.text('Sem permissão'), findsOneWidget);
    });
  });

  group('sangria e suprimento', () {
    testWidgets('sangria: prévia do dinheiro esperado e registro', (t) async {
      api.on('POST /api/caixa/$idAberto/movimentacao', (_) => const Resp(204));
      await abrir(t, '/caixa/atual');
      await t.tap(find.text('Sangria / suprimento'));
      await t.pumpAndSettle();
      expect(find.text('Nova movimentação'), findsOneWidget);

      final campos = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
      await digitar(t, campos.at(0), '50000');
      expect(find.text('620,00'), findsOneWidget);
      final botao = find.text('Registrar sangria de R\$ 500,00');
      expect(botao, findsOneWidget);
      await t.tap(botao);
      await t.pump();
      expect(api.chamadas('POST /api/caixa/$idAberto/movimentacao'), isEmpty, reason: 'descrição é obrigatória');

      await digitar(t, campos.at(1), 'Depósito no banco');
      await t.tap(botao);
      await t.pumpAndSettle();
      final req = api.chamadas('POST /api/caixa/$idAberto/movimentacao').single;
      expect(corpo(req), {'tipo': 1, 'descricao': 'Depósito no banco', 'valor': 500.0});
      expect(find.text('Nova movimentação'), findsNothing);
      expect(find.text('Sangria registrada'), findsOneWidget);
    });

    testWidgets('sangria maior que o esperado na gaveta é barrada', (t) async {
      await abrir(t, '/caixa/atual');
      await t.tap(find.text('Sangria / suprimento'));
      await t.pumpAndSettle();
      final campos = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
      await digitar(t, campos.at(0), '200000');
      await digitar(t, campos.at(1), 'Banco');
      expect(find.text('A sangria passa do dinheiro esperado na gaveta.'), findsOneWidget);
      await t.tap(find.text('Registrar sangria de R\$ 2.000,00'));
      await t.pump();
      expect(api.chamadas('POST /api/caixa/$idAberto/movimentacao'), isEmpty);
    });

    testWidgets('suprimento soma ao esperado', (t) async {
      api.on('POST /api/caixa/$idAberto/movimentacao', (_) => const Resp(204));
      await abrir(t, '/caixa/atual');
      await t.tap(find.text('Sangria / suprimento'));
      await t.pumpAndSettle();
      await t.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Suprimento')));
      await t.pump();
      final campos = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
      await digitar(t, campos.at(0), '5000');
      await digitar(t, campos.at(1), 'Moedas');
      expect(find.text('1.170,00'), findsOneWidget);
      await t.tap(find.text('Registrar suprimento de R\$ 50,00'));
      await t.pumpAndSettle();
      expect(corpo(api.chamadas('POST /api/caixa/$idAberto/movimentacao').single)['tipo'], 2);
    });

    testWidgets('erro da API no campo aparece no próprio campo', (t) async {
      api.on('POST /api/caixa/$idAberto/movimentacao',
          (_) => Resp(422, problema(422, 'insufficient_cash', 'A sangria não pode passar do dinheiro na gaveta (R\$ 100,00).', field: 'valor')));
      await abrir(t, '/caixa/atual');
      await t.tap(find.text('Sangria / suprimento'));
      await t.pumpAndSettle();
      final campos = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
      await digitar(t, campos.at(0), '50000');
      await digitar(t, campos.at(1), 'Banco');
      await t.tap(find.text('Registrar sangria de R\$ 500,00'));
      await t.pumpAndSettle();
      expect(find.text('A sangria não pode passar do dinheiro na gaveta (R\$ 100,00).'), findsOneWidget);
      expect(find.text('Nova movimentação'), findsOneWidget);
    });
  });

  group('fechar caixa', () {
    testWidgets('contado × esperado: falta, observação e fechamento', (t) async {
      api.on('POST /api/caixa/$idAberto/fechar', (_) => const Resp(204));
      api.on('GET /api/caixa/$idAberto', (_) => caixaAtual());
      final c = await abrir(t, '/caixa/atual/fechar');
      expect(find.text('Dinheiro contado na gaveta'), findsOneWidget);
      expect(find.text('Pix e cartões (conferidos pelo sistema)'), findsOneWidget);
      expect(find.text('2.442,90'), findsOneWidget);
      expect(find.text('Depois de fechado, o caixa não pode ser reaberto.'), findsOneWidget);

      final campo = find.byType(TextField).first;
      await digitar(t, campo, '110500');
      expect(find.text('Falta na gaveta'), findsOneWidget);
      expect(find.text('−R\$ 15,00'), findsOneWidget);
      expect(find.text('Observação sobre a diferença'), findsOneWidget);
      await digitar(t, find.byType(TextField).at(1), 'Troco a mais');

      await t.tap(find.widgetWithText(InkWell, 'Fechar caixa').last);
      await t.pumpAndSettle();
      final req = api.chamadas('POST /api/caixa/$idAberto/fechar').single;
      expect(corpo(req), {'valorFechamento': 1105.0, 'observacao': 'Troco a mais'});
      expect(rota(c), '/caixa/$idAberto');
    });

    testWidgets('bateu certinho esconde a observação; sobra fica âmbar', (t) async {
      await abrir(t, '/caixa/atual/fechar');
      await digitar(t, find.byType(TextField).first, '112000');
      expect(find.text('Bateu certinho'), findsOneWidget);
      expect(find.text('Observação sobre a diferença'), findsNothing);
      await digitar(t, find.byType(TextField).first, '112500');
      expect(find.text('Sobra na gaveta'), findsOneWidget);
      expect(find.text('+R\$ 5,00'), findsOneWidget);
    });

    testWidgets('sem valor contado não fecha', (t) async {
      await abrir(t, '/caixa/atual/fechar');
      await t.tap(find.widgetWithText(InkWell, 'Fechar caixa').last);
      await t.pump();
      expect(api.chamadas('POST /api/caixa/$idAberto/fechar'), isEmpty);
    });
  });

  group('abrir caixa', () {
    setUp(() {
      api.on('GET /api/caixa/aberto', (_) => const Resp(204));
      api.on('GET /api/caixa', (_) => pagina([caixaDaLista(id: idFechado, abertura: '2026-12-12T08:03:00', fechamento: '2026-12-12T19:02:00', contado: 200)]));
    });

    testWidgets('sugere o que ficou na gaveta e abre', (t) async {
      api.on('POST /api/caixa', (_) => Resp(201, caixaAberto()));
      final c = await abrir(t, '/caixa/abrir');
      expect(api.chamadas('GET /api/caixa').single.queryParameters, containsPair('status', 2));
      expect(find.text('Abrir caixa'), findsWidgets);
      expect(find.text('Caixa fechado'), findsOneWidget);
      expect(find.text('200,00'), findsOneWidget);
      expect(find.textContaining('Ficou na gaveta no fechamento de'), findsOneWidget);

      api.on('GET /api/caixa/aberto', (_) => caixaAberto());
      await t.tap(find.widgetWithText(InkWell, 'Abrir caixa'));
      await t.pumpAndSettle();
      expect(corpo(api.chamadas('POST /api/caixa').single), {'valorAbertura': 200.0});
      expect(rota(c), '/caixa/atual');
      expect(find.text('Dinheiro esperado na gaveta'), findsOneWidget);
    });

    testWidgets('caixa já aberto em outro aparelho: mostra o motivo', (t) async {
      api.on('POST /api/caixa',
          (_) => Resp(409, problema(409, 'conflict', 'Já existe um caixa aberto. Feche o caixa atual antes de abrir um novo.')));
      await abrir(t, '/caixa/abrir');
      await t.tap(find.widgetWithText(InkWell, 'Abrir caixa'));
      await t.pumpAndSettle();
      expect(find.textContaining('Já existe um caixa aberto'), findsOneWidget);
    });

    testWidgets('sem fechamento anterior o campo começa vazio', (t) async {
      api.on('GET /api/caixa', (_) => pagina([]));
      await abrir(t, '/caixa/abrir');
      expect(find.textContaining('Ficou na gaveta'), findsNothing);
      expect(find.text('0,00'), findsOneWidget); // dica do campo
    });
  });

  group('lista de caixas', () {
    setUp(() {
      api.on('GET /api/caixa', (_) => pagina([
            caixaDaLista(id: idAberto, abertura: '2026-12-14T08:12:00', vendas: 3482.90),
            caixaDaLista(id: idFechado, abertura: '2026-12-12T08:03:00', fechamento: '2026-12-12T19:02:00', vendas: 4120.30, falta: 12.5),
            caixaDaLista(id: 'c3', abertura: '2026-12-11T08:10:00', fechamento: '2026-12-11T18:55:00', vendas: 2980),
            caixaDaLista(id: 'c4', abertura: '2026-12-10T08:00:00', fechamento: '2026-12-10T19:10:00', vendas: 3315.70, sobra: 5),
          ]));
      api.on('GET /api/caixa/summary', (_) => {'count': 13, 'totalVendas': 41885.0, 'diferencas': -7.5});
    });

    testWidgets('resumo, linhas com diferença e filtros', (t) async {
      final c = await abrir(t, '/caixa');
      expect(find.text('Caixas'), findsWidgets);
      expect(find.text('13'), findsOneWidget);
      expect(find.text('R\$ 41.885,00'), findsOneWidget);
      expect(find.text('−7,50'), findsOneWidget);
      expect(find.text('R\$ 3.482,90'), findsOneWidget);
      expect(find.text('Aberto'), findsWidgets);
      expect(find.text('Falta R\$ 12,50'), findsOneWidget);
      expect(find.text('Sem diferença'), findsOneWidget);
      expect(find.text('Sobra R\$ 5,00'), findsOneWidget);
      expect(find.text('08:03 – 19:02'), findsOneWidget);

      final q = api.chamadas('GET /api/caixa').last.queryParameters;
      expect(q['from'], isNotNull, reason: 'começa no mês atual');

      await t.tap(find.text('Com diferença'));
      await t.pumpAndSettle();
      expect(api.chamadas('GET /api/caixa').last.queryParameters['comDiferenca'], true);
      expect(api.chamadas('GET /api/caixa/summary').last.queryParameters['comDiferenca'], true);

      await t.tap(find.text('Falta R\$ 12,50'));
      await t.pumpAndSettle();
      expect(rota(c), '/caixa/$idFechado');
    });

    testWidgets('caixa aberto na lista leva ao caixa atual', (t) async {
      final c = await abrir(t, '/caixa');
      await t.tap(find.text('R\$ 3.482,90'));
      await t.pumpAndSettle();
      expect(rota(c), '/caixa/atual');
    });

    testWidgets('vazio', (t) async {
      api.on('GET /api/caixa', (_) => pagina([]));
      api.on('GET /api/caixa/summary', (_) => {'count': 0, 'totalVendas': 0, 'diferencas': 0});
      await abrir(t, '/caixa');
      expect(find.text('Nenhum caixa neste período'), findsOneWidget);
    });
  });

  group('detalhe do caixa fechado', () {
    testWidgets('esperado × contado, observação e compartilhar o PDF', (t) async {
      List<int>? enviado;
      String? nome;
      api.on('GET /api/caixa/$idFechado/report/pdf', (_) => 'PDF');
      await abrir(t, '/caixa/$idFechado', overrides: [
        compartilharProvider.overrideWithValue((bytes, n, mime) async {
          enviado = bytes;
          nome = n;
        }),
      ]);
      expect(find.text('Caixa de 12/12'), findsOneWidget);
      expect(find.text('12/12 · 08:03 às 19:02'), findsOneWidget);
      expect(find.text('Fechado'), findsOneWidget);
      expect(find.text('1.492,50'), findsOneWidget);
      expect(find.text('1.480,00'), findsOneWidget);
      expect(find.text('−12,50'), findsOneWidget);
      expect(find.text('“Troco dado a mais numa venda da tarde.”'), findsOneWidget);
      expect(find.text('1 venda · R\$ 4.120,30'), findsOneWidget);

      await t.tap(find.text('Compartilhar resumo do caixa'));
      await t.pumpAndSettle();
      expect(enviado, isNotEmpty);
      expect(nome, endsWith('.pdf'));
    });

    testWidgets('erro ao carregar tem "Tentar novamente"', (t) async {
      api.on('GET /api/caixa/$idFechado', (_) => const SemRede());
      await abrir(t, '/caixa/$idFechado');
      expect(find.text('Tentar novamente'), findsOneWidget);
      api.on('GET /api/caixa/$idFechado', (_) => caixaFechado());
      await t.tap(find.text('Tentar novamente'));
      await t.pumpAndSettle();
      expect(find.text('1.492,50'), findsOneWidget);
    });
  });
}
