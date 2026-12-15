import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers.dart';
import '../data/venda.dart';
import '../data/venda_resumo.dart';
import 'rascunho.dart';

/// Envia a venda guardada no aparelho e finaliza, podendo repetir quantas vezes for preciso.
///
/// Cada passo começa conferindo o que já está no servidor (os ids vêm do app):
/// 1. a venda existe? senão cria (Aberta, com cliente, desconto e acréscimo gerais);
/// 2. itens: apaga os que mudaram ou saíram, lança os que faltam (o servidor recalcula o total);
/// 3. cabeçalho: cliente, desconto e acréscimo, com o total dos itens do servidor;
/// 4. pagamentos: mesma conferência dos itens;
/// 5. finaliza (o servidor aceita repetir o pedido e abate o estoque uma vez só).
///
/// Se a rede cair, a venda continua Aberta no servidor e inteira no aparelho; a próxima chamada
/// segue de onde parou. Venda já finalizada volta sem enviar nada.
class FinalizadorVenda {
  const FinalizadorVenda(this._api);
  final ApiClient _api;

  VendasApi get _vendas => VendasApi(_api);

  static bool _igual(double a, double b) => (a - b).abs() < 0.005;

  Future<VendaDetalhe> finalizar(RascunhoVenda r) async {
    var s = await _vendas.buscar(r.id);
    if (s == null) {
      await _api.post('/api/sales', data: {
        'saleId': r.id,
        'employeeId': r.funcionarioId,
        'clientId': r.cliente?.id,
        'discount': r.desconto,
        'addition': r.acrescimo,
      });
      s = (await _vendas.buscar(r.id))!;
    }
    if (s.status == StatusVenda.finalizada) return _vendas.completar(s);
    if (s.status == StatusVenda.cancelada) {
      throw ApiError(status: 409, code: 'sale_cancelled', message: 'Esta venda foi cancelada e não pode ser finalizada.');
    }

    // Itens.
    final querItens = {for (final i in r.itens) i.id: i};
    final ficam = <String>{};
    for (final si in s.itens) {
      final d = querItens[si.id];
      final igual = d != null &&
          d.produtoId == si.produtoId &&
          d.quantidade == si.quantidade &&
          _igual(d.desconto, si.desconto) &&
          _igual(d.acrescimo, si.acrescimo);
      if (igual) {
        ficam.add(si.id);
      } else {
        await _api.delete('/api/saleitems/${si.id}');
      }
    }
    for (final i in r.itens.where((i) => !ficam.contains(i.id))) {
      await _api.post('/api/saleitems', data: {
        'saleItemId': i.id,
        'saleId': r.id,
        'productId': i.produtoId,
        'quantity': i.quantidade,
        'discount': i.desconto,
        'addition': i.acrescimo,
      });
    }

    // Cabeçalho: o PUT grava o total enviado, então ele sai dos itens que o servidor tem agora.
    s = (await _vendas.buscar(r.id))!;
    final somaItens = s.itens.fold<double>(0, (t, i) => t + i.total);
    final totalCerto = somaItens - r.desconto + r.acrescimo;
    if (s.clienteId != r.cliente?.id || !_igual(s.desconto, r.desconto) || !_igual(s.acrescimo, r.acrescimo) || !_igual(s.total, totalCerto)) {
      await _api.put('/api/sales/${r.id}', data: {
        'saleId': r.id,
        'employeeId': r.funcionarioId,
        'clientId': r.cliente?.id,
        'discount': r.desconto,
        'addition': r.acrescimo,
        'totalAmount': totalCerto,
      });
    }

    // Pagamentos.
    final querPags = {for (final p in r.pagamentos) p.id: p};
    final pagsFicam = <String>{};
    for (final sp in s.pagamentos) {
      final d = querPags[sp.id];
      if (d != null && d.formaId == sp.formaId && _igual(d.valor, sp.valor)) {
        pagsFicam.add(sp.id);
      } else {
        await _api.delete('/api/salepayments/${sp.id}');
      }
    }
    for (final p in r.pagamentos.where((p) => !pagsFicam.contains(p.id))) {
      await _api.post('/api/salepayments', data: {
        'salePaymentId': p.id,
        'saleId': r.id,
        'paymentMethodId': p.formaId,
        'amount': p.valor,
        'installments': 1,
      });
    }

    await _api.post('/api/sales/${r.id}/finalize');
    return _vendas.porId(r.id);
  }
}

final finalizadorProvider = Provider<FinalizadorVenda>((ref) => FinalizadorVenda(ref.watch(apiClientProvider)));
