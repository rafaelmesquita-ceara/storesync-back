import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/core/api/api_error.dart';
import 'package:storesync_app/core/api/paginated.dart';
import 'package:storesync_app/ui/ui.dart';

import '../helpers.dart';

void main() {
  Future<Paginated<int>> numeros(int total, int limit, int offset) async =>
      Paginated(items: [for (var i = offset; i < total && i < offset + limit; i++) i], totalCount: total, limit: limit, offset: offset);

  Widget lista(PagedController<int, int> c) => SsPagedList<int, int>(
    controller: c,
    itemBuilder: (_, n, _) => SizedBox(height: 64, child: Text('item $n')),
    empty: const SsEmptyState(icon: SsIcons.produto, title: 'Nenhum produto'),
  );

  testWidgets('skeleton e depois os itens', (t) async {
    final c = PagedController<int, int>(fetch: numeros, filtro: 5, pageSize: 30);
    await pumpUi(t, lista(c));
    expect(find.byType(SsSkeletonList), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('item 0'), findsOneWidget);
    expect(find.text('item 4'), findsOneWidget);
  });

  testWidgets('vazio mostra o estado vazio', (t) async {
    final c = PagedController<int, int>(fetch: numeros, filtro: 0);
    await pumpUi(t, lista(c));
    await t.pumpAndSettle();
    expect(find.text('Nenhum produto'), findsOneWidget);
  });

  testWidgets('erro mostra tentar novamente e recarrega', (t) async {
    var falhar = true;
    final c = PagedController<int, int>(
      fetch: (f, l, o) async {
        if (falhar) throw ApiError(status: 0, code: ApiError.network, message: 'x');
        return numeros(f, l, o);
      },
      filtro: 3,
    );
    await pumpUi(t, lista(c));
    await t.pumpAndSettle();
    expect(find.text('Não carregou'), findsOneWidget);
    falhar = false;
    await t.tap(find.text('Tentar novamente'));
    await t.pumpAndSettle();
    expect(find.text('item 2'), findsOneWidget);
  });

  testWidgets('rolar até o fim carrega a próxima página', (t) async {
    final c = PagedController<int, int>(fetch: numeros, filtro: 100, pageSize: 30);
    await pumpUi(t, lista(c));
    await t.pumpAndSettle();
    expect(c.state.items, hasLength(30));
    await t.drag(find.byType(Scrollable).first, const Offset(0, -3000));
    await t.pumpAndSettle();
    expect(c.state.items.length, greaterThan(30));
  });
}
