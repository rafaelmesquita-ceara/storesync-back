import 'package:flutter/foundation.dart';

import '../../../core/json.dart';

/// Produto como aparece em listas e na busca. A F5 completa o cadastro.
@immutable
class ProdutoResumo {
  const ProdutoResumo({required this.id, required this.nome, required this.preco, required this.estoque, this.codigo, this.minimo});

  factory ProdutoResumo.fromJson(Map<String, Object?> j) => ProdutoResumo(
        id: j['productId']! as String,
        nome: (j['name'] as String?) ?? '',
        codigo: j['reference'] as String?,
        preco: dbl0(j['price']),
        estoque: int0(j['stockQuantity']),
        minimo: (j['minStock'] as num?)?.toInt(),
      );

  final String id;
  final String nome;
  final String? codigo;
  final double preco;
  final int estoque;

  /// Estoque mínimo próprio; nulo = padrão da loja.
  final int? minimo;

  bool get semEstoque => estoque <= 0;
}
