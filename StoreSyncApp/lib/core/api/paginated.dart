/// `PaginatedResult<T>` da API: `{ items, totalCount, limit, offset }`.
class Paginated<T> {
  const Paginated({
    required this.items,
    required this.totalCount,
    required this.limit,
    required this.offset,
  });

  final List<T> items;
  final int totalCount;
  final int limit;
  final int offset;

  bool get hasMore => offset + items.length < totalCount;

  factory Paginated.fromJson(Map<String, dynamic> json, T Function(Map<String, dynamic>) item) {
    final lista = (json['items'] as List?) ?? const [];
    return Paginated(
      items: [for (final e in lista) item(e as Map<String, dynamic>)],
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
      limit: (json['limit'] as num?)?.toInt() ?? 0,
      offset: (json['offset'] as num?)?.toInt() ?? 0,
    );
  }
}
