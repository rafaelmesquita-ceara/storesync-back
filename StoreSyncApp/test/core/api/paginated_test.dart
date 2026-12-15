import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/core/api/paginated.dart';

void main() {
  test('lê o PaginatedResult da API', () {
    final p = Paginated.fromJson(
      {
        'items': [
          {'n': 1},
          {'n': 2},
        ],
        'totalCount': 78,
        'limit': 2,
        'offset': 4,
      },
      (j) => j['n'] as int,
    );

    expect(p.items, [1, 2]);
    expect(p.totalCount, 78);
    expect(p.hasMore, isTrue);
  });

  test('última página não tem mais', () {
    final p = Paginated.fromJson(
      {'items': [{'n': 1}], 'totalCount': 5, 'limit': 50, 'offset': 4},
      (j) => j['n'] as int,
    );
    expect(p.hasMore, isFalse);
  });

  test('lista vazia', () {
    final p = Paginated.fromJson({'items': null, 'totalCount': 0, 'limit': 50, 'offset': 0}, (j) => j);
    expect(p.items, isEmpty);
    expect(p.hasMore, isFalse);
  });
}
