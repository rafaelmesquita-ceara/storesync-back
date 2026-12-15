import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/core/api/api_error.dart';
import 'package:storesync_app/core/auth/token_store.dart';
import 'package:storesync_app/core/providers.dart';
import 'package:storesync_app/features/vendas/data/venda.dart';
import 'package:storesync_app/features/vendas/data/venda_resumo.dart';
import 'package:storesync_app/features/vendas/pdv/finalizador.dart';
import 'package:storesync_app/features/vendas/pdv/rascunho.dart';
import 'package:storesync_app/features/vendas/pdv/rascunho_controller.dart';

import '../../fakes.dart';
import 'rascunho_test.dart' show bone, camiseta, dinheiro, pix;
import 'servidor_vendas.dart';

void main() {
  late FakeApi api;
  late ServidorVendas srv;
  late ProviderContainer c;

  RascunhoController ctl() => c.read(rascunhoProvider.notifier);
  RascunhoVenda r() => c.read(rascunhoProvider)!;
  Future<VendaDetalhe> finalizar() => c.read(finalizadorProvider).finalizar(r());

  setUp(() async {
    api = FakeApi();
    srv = ServidorVendas(api, produtos: {
      'p1': (nome: 'Camiseta básica P', preco: 49.90, estoque: 10),
      'p2': (nome: 'Boné aba curva', preco: 69.90, estoque: 2),
    });
    final tokens = MemoryTokenStore();
    await tokens.save(const Tokens(access: 'A', refresh: 'R'));
    c = ProviderContainer(retry: semRetentativa, overrides: await overridesDeTeste(api: api, tokens: tokens));
    addTearDown(c.dispose);
    ctl().iniciar(funcionarioId: 'e1', funcionarioNome: 'Marcos');
    ctl().adicionar(camiseta);
    ctl().adicionar(camiseta);
    ctl().adicionar(bone);
    ctl().descontoItem(r().itens.first.id, desconto: 10); // 89,80 + 69,90 = 159,70
    ctl().descontoGeral(desconto: 0.70, acrescimo: 0); // 159,00
    ctl().adicionarPagamento(pix, 100);
    ctl().adicionarPagamento(dinheiro, 70); // troco 11,00
  });

  test('venda nova: cria, lança itens e pagamentos e finaliza', () async {
    final v = await finalizar();
    expect(v.status, StatusVenda.finalizada);
    expect(v.referencia, '01028');
    expect(v.total, closeTo(159.0, 0.001));
    expect(v.troco, closeTo(11.0, 0.001));
    expect(srv.itens, hasLength(2));
    expect(srv.pagamentos, hasLength(2));
    // Os ids vêm do app: repetir não duplica.
    expect(srv.vendas.keys.single, r().id);
    expect(srv.itens.keys.toSet(), r().itens.map((i) => i.id).toSet());

    final ordem = srv.ordem;
    expect(ordem.first, 'GET /api/sales/{id}');
    expect(ordem[1], 'POST /api/sales');
    expect(ordem.indexOf('POST /api/sales/{id}/finalize'), greaterThan(ordem.lastIndexOf('POST /api/salepayments')));
    expect(ordem.lastIndexOf('POST /api/saleitems'), lessThan(ordem.indexOf('POST /api/salepayments')));
    expect(ordem.where((o) => o == 'POST /api/sales/{id}/finalize'), hasLength(1));
  });

  test('a rede cai no meio: a nova tentativa continua sem duplicar nada', () async {
    srv.derrubar.add('POST /api/salepayments');
    await expectLater(finalizar(), throwsA(isA<ApiError>().having((e) => e.isNetwork, 'rede', isTrue)));
    expect(srv.vendas.values.single['status'], 1, reason: 'continua Aberta; estoque não muda');
    expect(srv.itens, hasLength(2));

    final v = await finalizar();
    expect(v.status, StatusVenda.finalizada);
    expect(srv.itens, hasLength(2));
    expect(srv.pagamentos, hasLength(2));
    expect(api.chamadas('POST /api/sales'), hasLength(1));
  });

  test('a resposta do finalizar se perde: na nova tentativa a venda já está finalizada', () async {
    srv.perderResposta.add('POST /api/sales/{id}/finalize');
    await expectLater(finalizar(), throwsA(isA<ApiError>()));
    expect(srv.vendas.values.single['status'], 2);

    final antes = api.requests.length;
    final v = await finalizar();
    expect(v.status, StatusVenda.finalizada);
    final novas = srv.ordem.sublist(antes);
    expect(novas, ['GET /api/sales/{id}'], reason: 'só confere; não lança nada de novo');
  });

  test('o carrinho mudou depois de enviado: troca o item no servidor', () async {
    srv.derrubar.add('POST /api/salepayments');
    await expectLater(finalizar(), throwsA(isA<ApiError>()));
    // Guardou e mudou a quantidade da camiseta antes de tentar de novo.
    ctl().alterarQuantidade(r().itens.first.id, 1);
    ctl().removerPagamento(r().pagamentos.last.id);
    ctl().adicionarPagamento(dinheiro, 120);

    final v = await finalizar();
    expect(v.status, StatusVenda.finalizada);
    expect(srv.itens.values.map((i) => i['quantity']), unorderedEquals([3, 1]));
    expect(v.total, closeTo(208.90, 0.001)); // 149,70 − 10 + 69,90 − 0,70
    expect(api.chamadas('POST /api/sales'), hasLength(1));
  });

  test('erro de negócio (estoque) não é tratado como queda de rede', () async {
    srv.produtos['p2'] = (nome: 'Boné aba curva', preco: 69.90, estoque: 0);
    await expectLater(
      finalizar(),
      throwsA(isA<ApiError>()
          .having((e) => e.isNetwork, 'rede', isFalse)
          .having((e) => e.message, 'mensagem', contains('Estoque insuficiente'))),
    );
  });
}
