import 'dart:convert';

import 'package:dio/dio.dart';

import '../../fakes.dart';

/// Backend de vendas em memória para os testes do PDV: guarda venda, itens e pagamentos,
/// recalcula o total como o `SaleItemRepository` e finaliza de forma idempotente.
class ServidorVendas {
  ServidorVendas(this.api, {Map<String, ({String nome, double preco, int estoque})>? produtos})
      : produtos = {...?produtos} {
    api.outras = _rota;
  }

  final FakeApi api;
  final Map<String, ({String nome, double preco, int estoque})> produtos;
  final Map<String, Map<String, Object?>> vendas = {};
  final Map<String, Map<String, Object?>> itens = {};
  final Map<String, Map<String, Object?>> pagamentos = {};
  final Map<String, String> formas = {'f1': 'Dinheiro', 'f2': 'Pix'};
  final Map<String, int> tiposForma = {'f1': 1, 'f2': 4};

  /// Próximas chamadas que caem (sem rede): "POST /api/salepayments" etc.
  final List<String> derrubar = [];

  /// Rota executa no servidor, mas a resposta se perde (sem rede para o app).
  final List<String> perderResposta = [];

  int _ref = 1027;

  Map<String, Object?> _corpo(RequestOptions o) =>
      ((o.data is String ? jsonDecode(o.data as String) : o.data) as Map).cast<String, Object?>();

  Object? _rota(RequestOptions o) {
    final chave = '${o.method} ${o.uri.path}';
    final generica = generico(chave);
    if (derrubar.remove(generica)) return const SemRede();
    final r = _executa(o);
    if (perderResposta.remove(generica)) return const SemRede();
    return r;
  }

  List<Map<String, Object?>> _itensDe(String id) => itens.values.where((i) => i['saleId'] == id).toList();
  List<Map<String, Object?>> _pagsDe(String id) => pagamentos.values.where((p) => p['saleId'] == id).toList();

  void _recalcula(String id) {
    final v = vendas[id]!;
    final soma = _itensDe(id).fold<double>(0, (s, i) => s + (i['totalPrice']! as double));
    v['totalAmount'] = soma - (v['discount']! as double) + (v['addition']! as double);
  }

  Map<String, Object?> detalhe(String id) => {
        ...vendas[id]!,
        'items': [
          for (final i in _itensDe(id))
            {
              ...i,
              'product': {
                'productId': i['productId'],
                'name': produtos[i['productId']]?.nome ?? 'Produto',
                'price': produtos[i['productId']]?.preco ?? 0,
                'reference': 'REF-${i['productId']}',
              },
            },
        ],
        'payments': [
          for (final p in _pagsDe(id))
            {
              ...p,
              'paymentMethod': {'paymentMethodId': p['paymentMethodId'], 'name': formas[p['paymentMethodId']], 'type': tiposForma[p['paymentMethodId']]},
            },
        ],
      };

  Object? _executa(RequestOptions o) {
    final seg = o.uri.pathSegments; // api, sales, {id}, finalize
    if (seg.length < 2 || seg[0] != 'api') return null;
    switch ((o.method, seg[1], seg.length)) {
      case ('GET', 'sales', 3):
        return vendas.containsKey(seg[2]) ? detalhe(seg[2]) : const Resp(404, {'status': 404, 'code': 'not_found', 'title': 'Não encontrado'});
      case ('POST', 'sales', 2):
        final b = _corpo(o);
        final id = b['saleId']! as String;
        if (vendas.containsKey(id)) return Resp(409, problema(409, 'duplicate', 'Registro duplicado.'));
        vendas[id] = {
          'saleId': id,
          'referencia': '0${++_ref}',
          'employeeId': b['employeeId'],
          'clientId': b['clientId'],
          'discount': (b['discount'] as num?)?.toDouble() ?? 0.0,
          'addition': (b['addition'] as num?)?.toDouble() ?? 0.0,
          'totalAmount': 0.0,
          'troco': 0.0,
          'status': 1,
          'saleDate': '2026-12-14T15:47:00',
        };
        return Resp(201, vendas[id]);
      case ('PUT', 'sales', 3):
        final b = _corpo(o);
        final v = vendas[seg[2]]!;
        v['clientId'] = b['clientId'];
        v['discount'] = (b['discount'] as num).toDouble();
        v['addition'] = (b['addition'] as num).toDouble();
        v['totalAmount'] = (b['totalAmount'] as num).toDouble();
        return const Resp(204);
      case ('POST', 'sales', 4) when seg[3] == 'finalize':
        final v = vendas[seg[2]]!;
        if (v['status'] == 2) return const Resp(204);
        final pago = _pagsDe(seg[2]).fold<double>(0, (s, p) => s + (p['amount']! as double));
        final total = v['totalAmount']! as double;
        if (pago + 0.001 < total) return Resp(400, problema(400, 'validation', 'Pagamento insuficiente.'));
        v['status'] = 2;
        v['troco'] = pago - total;
        return const Resp(204);
      case ('POST', 'sales', 4) when seg[3] == 'cancel':
        vendas[seg[2]]!['status'] = 3;
        return const Resp(204);
      case ('POST', 'saleitems', 2):
        final b = _corpo(o);
        final p = produtos[b['productId']]!;
        final q = (b['quantity']! as num).toInt();
        if (q > p.estoque) return Resp(400, problema(400, 'validation', 'Estoque insuficiente. Disponível: ${p.estoque}.'));
        final id = b['saleItemId']! as String;
        final desc = (b['discount'] as num?)?.toDouble() ?? 0.0;
        final acr = (b['addition'] as num?)?.toDouble() ?? 0.0;
        itens[id] = {
          'saleItemId': id,
          'saleId': b['saleId'],
          'productId': b['productId'],
          'quantity': q,
          'discount': desc,
          'addition': acr,
          'totalPrice': q * p.preco - desc + acr,
        };
        _recalcula(b['saleId']! as String);
        return Resp(201, itens[id]);
      case ('DELETE', 'saleitems', 3):
        final i = itens.remove(seg[2]);
        if (i != null) _recalcula(i['saleId']! as String);
        return const Resp(204);
      case ('POST', 'salepayments', 2):
        final b = _corpo(o);
        final id = b['salePaymentId']! as String;
        pagamentos[id] = {
          'salePaymentId': id,
          'saleId': b['saleId'],
          'paymentMethodId': b['paymentMethodId'],
          'amount': (b['amount']! as num).toDouble(),
          'installments': 1,
        };
        return Resp(201, pagamentos[id]);
      case ('DELETE', 'salepayments', 3):
        pagamentos.remove(seg[2]);
        return const Resp(204);
    }
    return null;
  }

  static String generico(String chave) =>
      chave.replaceAllMapped(RegExp(r'/api/(sales|saleitems|salepayments)/[^/]+'), (m) => '/api/${m[1]}/{id}');

  /// "POST /api/saleitems", "GET /api/sales/{id}", … na ordem em que chegaram.
  List<String> get ordem => [for (final o in api.requests) generico('${o.method} ${o.uri.path}')];
}
