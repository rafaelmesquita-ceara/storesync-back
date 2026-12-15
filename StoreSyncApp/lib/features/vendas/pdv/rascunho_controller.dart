import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/ids.dart';
import '../../../core/providers.dart';
import '../../clientes/data/cliente_resumo.dart';
import '../../produtos/data/produto_resumo.dart';
import '../data/venda.dart';
import 'rascunho.dart';

/// Resultado de "+1" no carrinho (toast "+1 Camiseta · agora 3" ou o motivo de não entrar).
@immutable
class ResultadoAdicao {
  const ResultadoAdicao({required this.adicionado, required this.quantidade, this.motivo});
  final bool adicionado;
  final int quantidade;
  final String? motivo;
}

/// Venda em andamento (uma por aparelho), salva no `shared_preferences` a cada mudança.
class RascunhoController extends Notifier<RascunhoVenda?> {
  static const chave = 'ss_venda_rascunho';

  @override
  RascunhoVenda? build() {
    final s = ref.watch(prefsProvider).raw.getString(chave);
    if (s == null) return null;
    try {
      return RascunhoVenda.fromJson((jsonDecode(s) as Map).cast<String, Object?>());
    } on Object {
      return null; // Guardado num formato antigo/corrompido: começa do zero.
    }
  }

  void _salvar(RascunhoVenda? r) {
    state = r;
    final p = ref.read(prefsProvider).raw;
    if (r == null) {
      p.remove(chave);
    } else {
      p.setString(chave, jsonEncode(r.toJson()));
    }
  }

  RascunhoVenda get _r => state ?? (throw StateError('Nenhuma venda em andamento.'));

  /// Começa uma venda (se já houver uma guardada, continua nela).
  void iniciar({required String funcionarioId, String? funcionarioNome}) {
    if (state != null) return;
    _salvar(RascunhoVenda(id: novoId(), funcionarioId: funcionarioId, funcionarioNome: funcionarioNome, criadaEm: DateTime.now()));
  }

  /// Troca pela venda retomada do servidor.
  void carregar(RascunhoVenda r) => _salvar(r);

  void descartar() => _salvar(null);

  void marcarReferencia(String referencia) {
    if (state != null && state!.referencia != referencia) _salvar(_r.copyWith(referencia: referencia));
  }

  ResultadoAdicao adicionar(ProdutoResumo p) {
    final r = _r;
    final atual = r.itemDoProduto(p.id);
    if (p.estoque <= 0 && atual == null) return const ResultadoAdicao(adicionado: false, quantidade: 0, motivo: 'Sem estoque');
    if (atual == null) {
      _salvar(r.copyWith(itens: [
        ...r.itens,
        ItemRascunho(id: novoId(), produtoId: p.id, nome: p.nome, codigo: p.codigo, preco: p.preco, estoque: p.estoque, quantidade: 1),
      ]));
      return const ResultadoAdicao(adicionado: true, quantidade: 1);
    }
    final estoque = p.estoque > atual.estoque ? p.estoque : atual.estoque;
    if (atual.quantidade >= estoque) {
      return ResultadoAdicao(adicionado: false, quantidade: atual.quantidade, motivo: 'Máx. em estoque ($estoque)');
    }
    final novo = atual.copyWith(quantidade: atual.quantidade + 1, estoque: estoque);
    _salvar(r.copyWith(itens: [for (final i in r.itens) i.id == atual.id ? novo : i]));
    return ResultadoAdicao(adicionado: true, quantidade: novo.quantidade);
  }

  /// "Desfazer" do toast: tira a unidade que acabou de entrar.
  void desfazerAdicao(String produtoId) {
    final r = _r;
    final i = r.itemDoProduto(produtoId);
    if (i == null) return;
    _salvar(r.copyWith(
      itens: i.quantidade <= 1
          ? [for (final x in r.itens) if (x.id != i.id) x]
          : [for (final x in r.itens) x.id == i.id ? x.copyWith(quantidade: i.quantidade - 1) : x],
    ));
  }

  void alterarQuantidade(String itemId, int delta) {
    final r = _r;
    _salvar(r.copyWith(itens: [
      for (final i in r.itens)
        if (i.id == itemId) i.copyWith(quantidade: (i.quantidade + delta).clamp(1, i.estoque < 1 ? 1 : i.estoque)) else i,
    ]));
  }

  /// Desconto/acréscimo do item (R$). O desconto não passa do valor do item.
  void descontoItem(String itemId, {double desconto = 0, double acrescimo = 0}) {
    final r = _r;
    final item = r.itens.firstWhere((i) => i.id == itemId);
    if (desconto < 0 || acrescimo < 0) throw ArgumentError('Desconto e acréscimo não podem ser negativos.');
    if (desconto > item.bruto + 0.005) {
      throw ArgumentError('O desconto não pode passar de ${Fmt.moeda(item.bruto)}.');
    }
    _salvar(r.copyWith(itens: [for (final i in r.itens) i.id == itemId ? i.copyWith(desconto: desconto, acrescimo: acrescimo) : i]));
  }

  /// Remove o item; devolve (item, posição) para o "Desfazer".
  (ItemRascunho, int) remover(String itemId) {
    final r = _r;
    final pos = r.itens.indexWhere((i) => i.id == itemId);
    final item = r.itens[pos];
    _salvar(r.copyWith(itens: [for (final i in r.itens) if (i.id != itemId) i]));
    return (item, pos);
  }

  void restaurar(ItemRascunho item, int pos) {
    final r = _r;
    final itens = [...r.itens]..insert(pos.clamp(0, r.itens.length), item);
    _salvar(r.copyWith(itens: itens));
  }

  /// Cliente da venda (nulo = Consumidor). Bloqueado não entra.
  void definirCliente(ClienteResumo? c) {
    if (c != null && c.status == StatusCliente.bloqueado) {
      throw StateError('O cliente ${c.nome} está bloqueado e não pode ser vinculado a vendas.');
    }
    final r = _r;
    _salvar(c == null ? r.copyWith(limparCliente: true) : r.copyWith(cliente: ClienteRascunho(id: c.id, nome: c.nome)));
  }

  void descontoGeral({double desconto = 0, double acrescimo = 0}) {
    final r = _r;
    final base = r.itens.fold<double>(0, (s, i) => s + i.total);
    if (desconto < 0 || acrescimo < 0) throw ArgumentError('Desconto e acréscimo não podem ser negativos.');
    if (desconto > base + acrescimo + 0.005) throw ArgumentError('O desconto não pode passar de ${Fmt.moeda(base + acrescimo)}.');
    _salvar(r.copyWith(desconto: desconto, acrescimo: acrescimo));
  }

  void adicionarPagamento(FormaPagamento forma, double valor) {
    final r = _r;
    _salvar(r.copyWith(pagamentos: [
      ...r.pagamentos,
      PagamentoRascunho(id: novoId(), formaId: forma.id, nome: forma.nome, tipo: forma.tipo, valor: valor),
    ]));
  }

  void removerPagamento(String id) {
    final r = _r;
    _salvar(r.copyWith(pagamentos: [for (final p in r.pagamentos) if (p.id != id) p]));
  }
}

final rascunhoProvider = NotifierProvider<RascunhoController, RascunhoVenda?>(RascunhoController.new);
