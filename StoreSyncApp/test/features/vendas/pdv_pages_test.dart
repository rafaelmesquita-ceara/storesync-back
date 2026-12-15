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
import 'package:storesync_app/features/vendas/pdv/rascunho.dart';
import 'package:storesync_app/features/vendas/pdv/rascunho_controller.dart';
import 'package:storesync_app/ui/ui.dart';

import '../../fakes.dart';
import '../../fixtures.dart';
import 'rascunho_test.dart' show bone, camiseta, dinheiro;
import 'servidor_vendas.dart';

Map<String, Object?> produtoJson(String id, String nome, double preco, int estoque, {String? codigo}) => {
      'productId': id,
      'reference': codigo ?? 'REF-$id',
      'name': nome,
      'price': preco,
      'costPrice': preco / 2,
      'stockQuantity': estoque,
      'minStock': null,
    };

Map<String, Object?> clienteJson(String id, String nome, {int status = 1}) => {
      'clientId': id,
      'reference': 'CLI-$id',
      'name': nome,
      'cpfCnpj': null,
      'phone': null,
      'status': status,
    };

void main() {
  late FakeApi api;
  late ServidorVendas srv;
  late MemoryTokenStore tokens;

  Future<ProviderContainer> abrir(WidgetTester t, String rota, {void Function(RascunhoController c)? preparar, List<Override> overrides = const []}) async {
    final c = await pumpApp(t, api: api, tokens: tokens, overrides: [
      relogioProvider.overrideWithValue(() => DateTime(2026, 12, 14, 15, 47)),
      ...overrides,
    ]);
    if (preparar != null) {
      c.read(rascunhoProvider.notifier).iniciar(funcionarioId: '5c109def-66eb-4e07-8799-d1364f95e8ae', funcionarioNome: 'Marcos Andrade');
      preparar(c.read(rascunhoProvider.notifier));
    }
    unawaited(c.read(routerProvider).push(rota));
    await t.pumpAndSettle();
    return c;
  }

  Finder botao(String label) => find.byWidgetPredicate((w) => w is SsIconButton && w.label == label);

  String rota(ProviderContainer c) => c.read(routerProvider).state.uri.toString();
  RascunhoVenda? rascunho(ProviderContainer c) => c.read(rascunhoProvider);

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
      'GET /api/settings': (_) => {'metaDiariaLoja': null, 'estoqueLimiteBaixo': 3},
      'GET /api/paymentmethods': (_) => [
            {'paymentMethodId': 'f1', 'name': 'Dinheiro', 'type': 1, 'status': 1, 'sortOrder': 1},
            {'paymentMethodId': 'f2', 'name': 'Pix', 'type': 4, 'status': 1, 'sortOrder': 2},
            {'paymentMethodId': 'f3', 'name': 'Cheque', 'type': 2, 'status': 0, 'sortOrder': 3},
          ],
      'GET /api/products': (o) => pagina([
            produtoJson('p1', 'Camiseta básica P', 49.90, 10, codigo: '7891000123456'),
            produtoJson('p2', 'Boné aba curva', 69.90, 2),
            produtoJson('p3', 'Calça jeans 42', 159.90, 0),
          ]),
      'GET /api/sales': (_) => pagina([]),
      'GET /api/sales/summary': (_) => {'count': 0, 'total': 0, 'ticketMedio': 0, 'canceladas': 0},
      'GET /api/employees': (_) => pagina([]),
      'GET /api/clients': (_) => pagina([
            clienteJson('c1', 'Ana Souza'),
            clienteJson('c9', 'João Pereira', status: 3),
          ]),
    });
    srv = ServidorVendas(api, produtos: {
      'p1': (nome: 'Camiseta básica P', preco: 49.90, estoque: 10),
      'p2': (nome: 'Boné aba curva', preco: 69.90, estoque: 2),
    });
    tokens = MemoryTokenStore();
    await tokens.save(const Tokens(access: 'A', refresh: 'R'));
  });

  group('caixa fechado', () {
    testWidgets('abre o caixa na mesma tela e segue para a venda', (t) async {
      api.on('GET /api/caixa/aberto', (_) => const Resp(204));
      api.on('GET /api/caixa', (_) => pagina([]));
      api.on('POST /api/caixa', (_) => Resp(201, caixaAberto()));
      await abrir(t, '/vendas/nova');
      expect(find.text('Abra o caixa para vender'), findsOneWidget);
      await digitar(t, find.byType(TextField), '20000');
      api.on('GET /api/caixa/aberto', (_) => caixaAberto());
      await t.tap(find.text('Abrir caixa e vender'));
      await t.pumpAndSettle();
      expect(corpo(api.chamadas('POST /api/caixa').single), {'valorAbertura': 200.0});
      expect(find.text('Nova venda'), findsOneWidget);
      expect(find.text('Produto por nome ou código'), findsOneWidget);
    });
  });

  group('carrinho', () {
    testWidgets('busca, adiciona, trava no estoque e desfaz', (t) async {
      final c = await abrir(t, '/vendas/nova');
      expect(find.text('Carrinho vazio'), findsOneWidget);
      await t.tap(find.text('Produto por nome ou código'));
      await t.pumpAndSettle();
      expect(rota(c), '/vendas/nova/adicionar');
      expect(find.text('Sem estoque · não pode ser vendido'), findsOneWidget);
      expect(find.text('2 em estoque · baixo'), findsOneWidget);

      Finder mais(String nome) => botao('Adicionar $nome');
      await t.tap(mais('Boné aba curva'));
      await t.pump();
      expect(find.text('+1 Boné aba curva · agora 1'), findsOneWidget);
      await t.tap(mais('Boné aba curva'));
      await t.pump();
      expect(rascunho(c)!.itens.single.quantidade, 2);
      await t.tap(mais('Boné aba curva'));
      await t.pump();
      expect(rascunho(c)!.itens.single.quantidade, 2, reason: 'não passa do estoque');

      await t.pump(const Duration(milliseconds: 500)); // o toast novo entra depois que o anterior sai
      await t.tap(find.text('Desfazer').last);
      await t.pump();
      expect(rascunho(c)!.itens.single.quantidade, 1);
      await t.pumpAndSettle(const Duration(seconds: 5));

      await t.tap(find.textContaining('Ver carrinho'));
      await t.pumpAndSettle();
      expect(rota(c), '/vendas/nova');
      expect(find.text('Boné aba curva'), findsOneWidget);
      expect(find.text('R\$ 69,90'), findsWidgets);
    });

    testWidgets('quantidade, máximo do estoque, total e pagamento', (t) async {
      final c = await abrir(t, '/vendas/nova', preparar: (r) {
        r.adicionar(camiseta);
        r.adicionar(bone);
        r.adicionar(bone);
      });
      expect(find.text('Máx. em estoque (2)'), findsOneWidget);
      expect(find.text('3 itens · subtotal R\$ 189,70'), findsOneWidget);
      expect(find.text('R\$ 189,70'), findsWidgets);

      await t.tap(botao('Mais uma Camiseta básica P'));
      await t.pump();
      expect(rascunho(c)!.itens.first.quantidade, 2);
      await t.tap(botao('Menos uma Camiseta básica P'));
      await t.pump();
      expect(rascunho(c)!.itens.first.quantidade, 1);

      await t.tap(find.text('Pagamento'));
      await t.pumpAndSettle();
      expect(rota(c), '/vendas/nova/pagamento');
    });

    testWidgets('desconto no item e desconto geral', (t) async {
      final c = await abrir(t, '/vendas/nova', preparar: (r) => r.adicionar(camiseta));
      await t.tap(botao('Desconto em Camiseta básica P'));
      await t.pumpAndSettle();
      await digitar(t, find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField)).first, '1000');
      await t.tap(find.text('Aplicar'));
      await t.pumpAndSettle();
      expect(rascunho(c)!.itens.single.desconto, 10);
      expect(find.text('desc. −R\$ 10,00'), findsOneWidget);

      await t.tap(find.text('± Desconto / acréscimo geral'));
      await t.pumpAndSettle();
      final campos = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
      await digitar(t, campos.at(1), '500');
      await t.tap(find.text('Aplicar'));
      await t.pumpAndSettle();
      expect(rascunho(c)!.acrescimo, 5);
      expect(rascunho(c)!.total, closeTo(44.90, 0.001));
    });

    testWidgets('cliente: bloqueado aparece com aviso e é recusado', (t) async {
      final c = await abrir(t, '/vendas/nova', preparar: (r) => r.adicionar(camiseta));
      await t.tap(find.text('Cliente'));
      await t.pumpAndSettle();
      expect(find.text('Bloqueado'), findsOneWidget);
      await t.tap(find.text('João Pereira'));
      await t.pumpAndSettle();
      expect(find.textContaining('está bloqueado'), findsOneWidget);
      expect(rascunho(c)!.cliente, isNull);
      await t.tap(find.text('Entendi'));
      await t.pumpAndSettle();
      await t.tap(find.text('Ana Souza'));
      await t.pumpAndSettle();
      expect(rascunho(c)!.cliente?.nome, 'Ana Souza');
      expect(find.text('Ana Souza'), findsOneWidget);
    });

    testWidgets('deslizar remove e o toast desfaz', (t) async {
      final c = await abrir(t, '/vendas/nova', preparar: (r) {
        r.adicionar(camiseta);
        r.adicionar(bone);
      });
      await t.drag(find.text('Boné aba curva'), const Offset(-500, 0));
      await t.pumpAndSettle();
      expect(rascunho(c)!.itens, hasLength(1));
      expect(find.text('Boné aba curva removido'), findsOneWidget);
      await t.tap(find.text('Desfazer'));
      await t.pumpAndSettle();
      expect(rascunho(c)!.itens.map((i) => i.nome), ['Camiseta básica P', 'Boné aba curva']);
    });
  });

  group('pagamento e finalização', () {
    void doisItens(RascunhoController r) {
      r.adicionar(camiseta);
      r.adicionar(camiseta); // 99,80
      r.adicionar(bone); // 69,90 → 169,70
    }

    Finder forma(String nome) => find.byKey(ValueKey('forma-$nome'));

    testWidgets('Pix e dinheiro com troco; finaliza e mostra o troco', (t) async {
      final c = await abrir(t, '/vendas/nova/pagamento', preparar: doisItens);
      expect(find.text('R\$ 169,70'), findsWidgets);
      expect(forma('Cheque'), findsNothing, reason: 'forma inativa não aparece');

      await t.tap(forma('Pix'));
      await t.pump();
      final valor = find.byType(TextField).first;
      await digitar(t, valor, '10000');
      await t.tap(find.text('Adicionar'));
      await t.pump();
      expect(find.text('R\$ 69,70'), findsWidgets); // falta

      await t.tap(forma('Dinheiro'));
      await t.pump();
      await t.tap(find.text('R\$ 100'));
      await t.pump();
      await t.tap(find.text('Adicionar'));
      await t.pump();
      expect(find.text('R\$ 30,30'), findsWidgets); // troco

      await t.tap(find.text('Finalizar · troco R\$ 30,30'));
      await t.pumpAndSettle();
      expect(find.text('Venda finalizada'), findsOneWidget);
      expect(find.text('Troco a devolver'), findsOneWidget);
      expect(find.text('R\$ 30,30'), findsOneWidget);
      expect(rascunho(c), isNull, reason: 'venda concluída sai do aparelho');
      expect(srv.vendas.values.single['status'], 2);
      expect(rota(c), startsWith('/vendas/concluida/'));
    });

    testWidgets('Pix acima do que falta é barrado', (t) async {
      await abrir(t, '/vendas/nova/pagamento', preparar: doisItens);
      await t.tap(forma('Pix'));
      await t.pump();
      await digitar(t, find.byType(TextField).first, '20000');
      await t.tap(find.text('Adicionar'));
      await t.pump();
      expect(find.text('Só dinheiro gera troco. Falta R\$ 169,70.'), findsOneWidget);
    });

    testWidgets('a conexão cai ao finalizar: avisa, tenta de novo sozinho e conclui', (t) async {
      srv.derrubar.add('POST /api/sales/{id}/finalize');
      final c = await abrir(t, '/vendas/nova/pagamento', preparar: (r) {
        doisItens(r);
        r.adicionarPagamento(dinheiro, 200);
      });
      await t.tap(find.textContaining('Finalizar'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('A conexão caiu ao finalizar'), findsOneWidget);
      expect(find.textContaining('Tentando de novo em'), findsOneWidget);
      expect(rascunho(c), isNotNull);
      expect(srv.vendas.values.single['status'], 1, reason: 'não finalizou; estoque não mudou');

      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      expect(find.text('Venda finalizada'), findsOneWidget);
      expect(api.chamadas('POST /api/sales'), hasLength(1));
    });

    testWidgets('guardar e retomar depois mantém a venda no aparelho', (t) async {
      srv.derrubar.addAll(['POST /api/sales/{id}/finalize', 'GET /api/sales/{id}']);
      final c = await abrir(t, '/vendas/nova/pagamento', preparar: (r) {
        doisItens(r);
        r.adicionarPagamento(dinheiro, 200);
      });
      await t.tap(find.textContaining('Finalizar'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 500)); // sheet terminou de subir
      await t.tap(find.text('Guardar e retomar depois'));
      await t.pumpAndSettle();
      expect(rascunho(c)?.itens, hasLength(2));
      expect(rota(c), '/vendas');
      expect(find.textContaining('Venda guardada'), findsWidgets);
    });

    testWidgets('comprovante em texto', (t) async {
      String? texto;
      await abrir(t, '/vendas/nova/pagamento', preparar: (r) {
        doisItens(r);
        r.adicionarPagamento(dinheiro, 200);
      }, overrides: [
        compartilharTextoProvider.overrideWithValue((s, {assunto}) async => texto = s),
      ]);
      await t.tap(find.textContaining('Finalizar'));
      await t.pumpAndSettle();
      await t.tap(find.text('Comprovante'));
      await t.pumpAndSettle();
      expect(texto, contains('Camiseta básica P'));
      expect(texto, contains('Total: R\$ 169,70'));
      expect(texto, contains('Troco: R\$ 30,30'));
    });
  });
}
