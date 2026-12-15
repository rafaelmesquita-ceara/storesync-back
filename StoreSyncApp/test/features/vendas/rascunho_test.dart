import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/core/providers.dart';
import 'package:storesync_app/features/clientes/data/cliente_resumo.dart';
import 'package:storesync_app/features/produtos/data/produto_resumo.dart';
import 'package:storesync_app/features/vendas/data/venda.dart';
import 'package:storesync_app/features/vendas/pdv/rascunho.dart';
import 'package:storesync_app/features/vendas/pdv/rascunho_controller.dart';

import '../../fakes.dart';

const camiseta = ProdutoResumo(id: 'p1', nome: 'Camiseta básica P', codigo: '7891000123456', preco: 49.90, estoque: 10);
const bone = ProdutoResumo(id: 'p2', nome: 'Boné aba curva', preco: 69.90, estoque: 2);
const semEstoque = ProdutoResumo(id: 'p3', nome: 'Calça jeans 42', preco: 159.90, estoque: 0);

const dinheiro = FormaPagamento(id: 'f1', nome: 'Dinheiro', tipo: 1, ordem: 1);
const pix = FormaPagamento(id: 'f2', nome: 'Pix', tipo: 4, ordem: 2);

void main() {
  late ProviderContainer c;

  RascunhoController ctl() => c.read(rascunhoProvider.notifier);
  RascunhoVenda r() => c.read(rascunhoProvider)!;

  setUp(() async {
    c = ProviderContainer(overrides: await overridesDeTeste(api: FakeApi()));
    addTearDown(c.dispose);
    ctl().iniciar(funcionarioId: 'e1', funcionarioNome: 'Marcos Andrade');
  });

  group('carrinho', () {
    test('adicionar soma no mesmo item e trava no estoque', () {
      expect(ctl().adicionar(camiseta).quantidade, 1);
      expect(ctl().adicionar(camiseta).quantidade, 2);
      expect(r().itens, hasLength(1));

      ctl().adicionar(bone);
      ctl().adicionar(bone);
      final terceiro = ctl().adicionar(bone);
      expect(terceiro.adicionado, isFalse);
      expect(terceiro.motivo, 'Máx. em estoque (2)');
      expect(r().itens.last.quantidade, 2);
      expect(r().itens.last.noMaximo, isTrue);
    });

    test('produto sem estoque não entra', () {
      final res = ctl().adicionar(semEstoque);
      expect(res.adicionado, isFalse);
      expect(res.motivo, 'Sem estoque');
      expect(r().itens, isEmpty);
    });

    test('desfazer tira uma unidade (e o item, se era a última)', () {
      ctl().adicionar(camiseta);
      ctl().adicionar(camiseta);
      ctl().desfazerAdicao('p1');
      expect(r().itens.single.quantidade, 1);
      ctl().desfazerAdicao('p1');
      expect(r().itens, isEmpty);
    });

    test('quantidade: − não passa de 1, + não passa do estoque', () {
      ctl().adicionar(bone);
      final id = r().itens.single.id;
      ctl().alterarQuantidade(id, -1);
      expect(r().itens.single.quantidade, 1);
      ctl().alterarQuantidade(id, 5);
      expect(r().itens.single.quantidade, 2);
    });

    test('totais com desconto no item, desconto e acréscimo gerais', () {
      ctl().adicionar(camiseta);
      ctl().adicionar(camiseta); // 99,80
      ctl().adicionar(bone);
      ctl().adicionar(bone); // 139,80
      ctl().descontoItem(r().itens.first.id, desconto: 10);
      ctl().descontoGeral(desconto: 5, acrescimo: 2);
      final v = r();
      expect(v.quantidadeItens, 4);
      expect(v.subtotal, closeTo(239.60, 0.001));
      expect(v.descontos, closeTo(15, 0.001));
      expect(v.acrescimos, closeTo(2, 0.001));
      expect(v.total, closeTo(226.60, 0.001));
    });

    test('desconto do item não passa do valor do item', () {
      ctl().adicionar(camiseta);
      expect(() => ctl().descontoItem(r().itens.single.id, desconto: 60), throwsArgumentError);
    });
  });

  group('pagamento', () {
    setUp(() {
      ctl().adicionar(camiseta);
      ctl().adicionar(camiseta); // 99,80
    });

    test('pago, falta e troco só com dinheiro', () {
      ctl().adicionarPagamento(pix, 50);
      expect(r().pago, 50);
      expect(r().falta, closeTo(49.80, 0.001));
      expect(r().podeFinalizar, isFalse);
      ctl().adicionarPagamento(dinheiro, 60);
      expect(r().falta, 0);
      expect(r().troco, closeTo(10.20, 0.001));
      expect(r().podeFinalizar, isTrue);
    });

    test('Pix acima do que falta é recusado: só dinheiro gera troco', () {
      expect(validarPagamento(r(), pix, 120), 'Só dinheiro gera troco. Falta R\$ 99,80.');
      expect(validarPagamento(r(), dinheiro, 120), isNull);
      expect(validarPagamento(r(), pix, 0), 'Informe o valor.');
    });

    test('mudar o carrinho depois do pagamento recalcula a falta', () {
      ctl().adicionarPagamento(pix, 99.80);
      ctl().adicionar(camiseta);
      expect(r().falta, closeTo(49.90, 0.001));
    });

    test('remover pagamento', () {
      ctl().adicionarPagamento(pix, 10);
      ctl().removerPagamento(r().pagamentos.single.id);
      expect(r().pagamentos, isEmpty);
    });
  });

  group('cliente', () {
    test('bloqueado não entra na venda', () {
      const bloqueado = ClienteResumo(id: 'c9', nome: 'João Pereira', status: StatusCliente.bloqueado);
      expect(() => ctl().definirCliente(bloqueado), throwsStateError);
      ctl().definirCliente(const ClienteResumo(id: 'c1', nome: 'Ana Souza', status: StatusCliente.ativo));
      expect(r().cliente?.nome, 'Ana Souza');
      ctl().definirCliente(null);
      expect(r().cliente, isNull);
    });
  });

  group('guardado no aparelho', () {
    test('cada mudança é salva e volta igual ao reabrir', () async {
      ctl().adicionar(camiseta);
      ctl().definirCliente(const ClienteResumo(id: 'c1', nome: 'Ana Souza', status: StatusCliente.ativo));
      ctl().adicionarPagamento(dinheiro, 20);
      final salvo = c.read(prefsProvider).raw.getString(RascunhoController.chave);
      expect(salvo, isNotNull);
      final volta = RascunhoVenda.fromJson((jsonDecode(salvo!) as Map).cast<String, Object?>());
      expect(volta.id, r().id);
      expect(volta.itens.single.nome, 'Camiseta básica P');
      expect(volta.cliente?.id, 'c1');
      expect(volta.pagamentos.single.valor, 20);
      expect(volta.funcionarioId, 'e1');

      // Outro container (app reaberto) lê o mesmo rascunho.
      final c2 = ProviderContainer(overrides: [prefsProvider.overrideWithValue(c.read(prefsProvider))]);
      addTearDown(c2.dispose);
      expect(c2.read(rascunhoProvider)?.id, r().id);
    });

    test('descartar apaga do aparelho', () {
      ctl().adicionar(camiseta);
      ctl().descartar();
      expect(c.read(rascunhoProvider), isNull);
      expect(c.read(prefsProvider).raw.getString(RascunhoController.chave), isNull);
    });
  });
}
