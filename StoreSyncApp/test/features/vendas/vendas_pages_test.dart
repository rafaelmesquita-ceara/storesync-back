import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/app.dart';
import 'package:storesync_app/core/auth/token_store.dart';
import 'package:storesync_app/core/providers.dart';
import 'package:storesync_app/features/vendas/pdv/rascunho_controller.dart';

import '../../fakes.dart';
import '../../fixtures.dart';
import 'rascunho_test.dart' show camiseta;
import 'servidor_vendas.dart';

const idVenda = 'a1b2c3d4-0000-4000-8000-000000000001';

void main() {
  late FakeApi api;
  late ServidorVendas srv;
  late MemoryTokenStore tokens;

  Future<ProviderContainer> abrir(WidgetTester t, String rota, {bool push = true}) async {
    final c = await pumpApp(t, api: api, tokens: tokens, overrides: [
      relogioProvider.overrideWithValue(() => DateTime(2026, 12, 14, 17, 0)),
    ]);
    if (push) {
      unawaited(c.read(routerProvider).push(rota));
    } else {
      c.read(routerProvider).go(rota);
    }
    await t.pumpAndSettle();
    return c;
  }

  String rota(ProviderContainer c) => c.read(routerProvider).state.uri.toString();

  /// Venda no servidor simulado: 2 camisetas com desconto de 10, 1 boné; Pix 100 + dinheiro 70.
  void vendaNoServidor({int status = 2, String? clienteId}) {
    srv.vendas[idVenda] = {
      'saleId': idVenda,
      'referencia': '01028',
      'employeeId': 'e1',
      'employee': {'employeeId': 'e1', 'name': 'Marcos Andrade'},
      'clientId': clienteId,
      'discount': 0.0,
      'addition': 0.0,
      'totalAmount': 159.70,
      'troco': status == 2 ? 10.30 : 0.0,
      'status': status,
      'saleDate': '2026-12-13T15:47:00',
    };
    srv.itens['i1'] = {'saleItemId': 'i1', 'saleId': idVenda, 'productId': 'p1', 'quantity': 2, 'discount': 10.0, 'addition': 0.0, 'totalPrice': 89.80};
    srv.itens['i2'] = {'saleItemId': 'i2', 'saleId': idVenda, 'productId': 'p2', 'quantity': 1, 'discount': 0.0, 'addition': 0.0, 'totalPrice': 69.90};
    if (status == 2) {
      srv.pagamentos['pg1'] = {'salePaymentId': 'pg1', 'saleId': idVenda, 'paymentMethodId': 'f2', 'amount': 100.0};
      srv.pagamentos['pg2'] = {'salePaymentId': 'pg2', 'saleId': idVenda, 'paymentMethodId': 'f1', 'amount': 70.0};
    }
  }

  setUp(() async {
    api = FakeApi({
      'GET /api/users/me': (_) => me(),
      'GET /api/dashboard/inicio': (_) => inicioLoja(),
      'GET /api/caixa/aberto': (_) => caixaAberto(),
      'GET /api/settings': (_) => {'metaDiariaLoja': null, 'estoqueLimiteBaixo': 3},
      'GET /api/employees': (_) => pagina([
            {'employeeId': 'e1', 'name': 'Marcos Andrade'},
            {'employeeId': 'e2', 'name': 'Júlia Lima'},
          ]),
      'GET /api/sales': (_) => pagina([
            venda(),
            {...venda(), 'saleId': 'v2', 'referencia': '01025', 'status': 3, 'client': {'name': 'João Pereira'}, 'totalAmount': 412.0},
          ]),
      'GET /api/sales/summary': (_) => {'count': 6, 'total': 944.10, 'ticketMedio': 188.82, 'canceladas': 1},
      'GET /api/clients/c1': (_) => {'clientId': 'c1', 'name': 'Ana Souza', 'status': 1},
    });
    srv = ServidorVendas(api, produtos: {
      'p1': (nome: 'Camiseta básica P', preco: 49.90, estoque: 10),
      'p2': (nome: 'Boné aba curva', preco: 69.90, estoque: 2),
    });
    tokens = MemoryTokenStore();
    await tokens.save(const Tokens(access: 'A', refresh: 'R'));
  });

  group('lista', () {
    testWidgets('resumo do filtro, linhas e filtros de status e período', (t) async {
      final c = await abrir(t, '/vendas', push: false);
      expect(find.text('Vendas'), findsWidgets);
      expect(find.text('Caixa aberto'), findsOneWidget);
      expect(find.text('6'), findsOneWidget);
      expect(find.text('R\$ 944,10'), findsOneWidget);
      expect(find.text('R\$ 188,82'), findsOneWidget);
      expect(find.text('Cancelada'), findsOneWidget);
      final q0 = api.chamadas('GET /api/sales').last.queryParameters;
      expect(q0['from'], '2026-12-14');
      expect(q0['to'], '2026-12-14');

      await t.tap(find.text('Canceladas'));
      await t.pumpAndSettle();
      expect(api.chamadas('GET /api/sales').last.queryParameters['status'], 3);
      expect(api.chamadas('GET /api/sales/summary').last.queryParameters['status'], 3);

      await t.tap(find.text('Hoje'));
      await t.pumpAndSettle();
      await t.tap(find.text('7 dias'));
      await t.pumpAndSettle();
      expect(api.chamadas('GET /api/sales').last.queryParameters['from'], '2026-12-08');

      await t.tap(find.text('Funcionário: todos'));
      await t.pumpAndSettle();
      await t.tap(find.text('Júlia Lima'));
      await t.pumpAndSettle();
      expect(api.chamadas('GET /api/sales').last.queryParameters['employeeId'], 'e2');
      expect(find.text('Funcionário: Júlia Lima'), findsOneWidget);

      await t.tap(find.text('João Pereira'));
      await t.pumpAndSettle();
      expect(rota(c), '/vendas/v2');
    });

    testWidgets('venda guardada no aparelho aparece para continuar', (t) async {
      final c = await abrir(t, '/vendas', push: false);
      c.read(rascunhoProvider.notifier)
        ..iniciar(funcionarioId: 'e1')
        ..adicionar(camiseta);
      await t.pumpAndSettle();
      expect(find.text('Venda guardada neste aparelho'), findsOneWidget);
      await t.tap(find.text('Continuar'));
      await t.pumpAndSettle();
      expect(rota(c), '/vendas/nova');
    });
  });

  group('detalhe', () {
    testWidgets('finalizada: itens, totais, pagamentos e troco', (t) async {
      vendaNoServidor(clienteId: 'c1');
      await abrir(t, '/vendas/$idVenda');
      expect(find.text('Venda #01028'), findsOneWidget);
      expect(find.text('Finalizada'), findsOneWidget);
      expect(find.text('R\$ 159,70'), findsWidgets);
      expect(find.text('Ana Souza'), findsOneWidget);
      expect(find.text('Marcos Andrade'), findsOneWidget);
      expect(find.text('ITENS · 3'), findsOneWidget);
      expect(find.text('2 × R\$ 49,90 · desc. −R\$ 10,00'), findsOneWidget);
      expect(find.text('169,70'), findsOneWidget); // subtotal
      expect(find.text('−10,00'), findsOneWidget);
      expect(find.text('10,30'), findsOneWidget); // troco
      expect(find.text('Comprovante'), findsOneWidget);
    });

    testWidgets('cancelar pede confirmação e devolve o estoque', (t) async {
      vendaNoServidor();
      await abrir(t, '/vendas/$idVenda');
      await t.tap(find.text('Cancelar venda'));
      await t.pumpAndSettle();
      expect(find.text('Cancelar a venda #01028?'), findsOneWidget);
      expect(find.text('Os 3 itens voltam para o estoque.'), findsOneWidget);
      await t.tap(find.text('Manter venda'));
      await t.pumpAndSettle();
      expect(srv.vendas[idVenda]!['status'], 2);

      await t.tap(find.text('Cancelar venda'));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancelar venda').last);
      await t.pumpAndSettle();
      expect(srv.vendas[idVenda]!['status'], 3);
      expect(find.text('Cancelada'), findsOneWidget);
      expect(find.text('Cancelar venda'), findsNothing);
    });

    testWidgets('aberta: retomar carrega no PDV', (t) async {
      vendaNoServidor(status: 1);
      api.on('GET /api/products', (_) => pagina([]));
      final c = await abrir(t, '/vendas/$idVenda');
      expect(find.text('Aberta'), findsOneWidget);
      await t.tap(find.text('Retomar venda'));
      await t.pumpAndSettle();
      final r = c.read(rascunhoProvider)!;
      expect(r.id, idVenda);
      expect(r.itens, hasLength(2));
      expect(r.referencia, '01028');
      expect(rota(c), '/vendas/nova');
    });
  });
}
