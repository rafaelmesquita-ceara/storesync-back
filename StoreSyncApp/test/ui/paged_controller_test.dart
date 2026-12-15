import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/core/api/api_error.dart';
import 'package:storesync_app/core/api/paginated.dart';
import 'package:storesync_app/ui/paged_controller.dart';

void main() {
  /// API falsa com 120 números; filtro = só pares quando 'pares'.
  late List<(String?, int, int)> chamadas;
  Object? falha;

  Future<Paginated<int>> fetch(String? filtro, int limit, int offset) async {
    chamadas.add((filtro, limit, offset));
    if (falha != null) throw falha!;
    final todos = [for (var i = 0; i < 120; i++) if (filtro != 'pares' || i.isEven) i];
    return Paginated(
      items: todos.skip(offset).take(limit).toList(),
      totalCount: todos.length,
      limit: limit,
      offset: offset,
    );
  }

  setUp(() {
    chamadas = [];
    falha = null;
  });

  test('carrega a primeira página', () async {
    final c = PagedController<int, String?>(fetch: fetch, filtro: null, pageSize: 50);
    expect(c.state.status, PagedStatus.carregando);

    await c.load();

    expect(c.state.status, PagedStatus.pronto);
    expect(c.state.items, hasLength(50));
    expect(c.state.totalCount, 120);
    expect(c.state.hasMore, isTrue);
  });

  test('carrega mais até acabar e não pede além do fim', () async {
    final c = PagedController<int, String?>(fetch: fetch, filtro: null, pageSize: 50);
    await c.load();
    await c.loadMore();
    await c.loadMore();
    await c.loadMore();

    expect(c.state.items, hasLength(120));
    expect(c.state.hasMore, isFalse);
    expect(chamadas.map((e) => e.$3), [0, 50, 100]);
  });

  test('loadMore em paralelo não duplica página', () async {
    final c = PagedController<int, String?>(fetch: fetch, filtro: null, pageSize: 50);
    await c.load();
    await Future.wait([c.loadMore(), c.loadMore()]);
    expect(c.state.items, hasLength(100));
  });

  test('trocar o filtro recomeça do zero', () async {
    final c = PagedController<int, String?>(fetch: fetch, filtro: null, pageSize: 50);
    await c.load();
    await c.setFiltro('pares');

    expect(c.filtro, 'pares');
    expect(c.state.items.first, 0);
    expect(c.state.items[1], 2);
    expect(c.state.totalCount, 60);
    expect(chamadas.last, ('pares', 50, 0));
  });

  test('lista vazia', () async {
    final c = PagedController<int, String?>(
        fetch: (_, l, o) async => Paginated(items: const [], totalCount: 0, limit: l, offset: o), filtro: null);
    await c.load();
    expect(c.state.status, PagedStatus.vazio);
  });

  test('erro na primeira página vira estado de erro com a mensagem', () async {
    falha = ApiError(status: 0, code: ApiError.network, message: 'Sem conexão');
    final c = PagedController<int, String?>(fetch: fetch, filtro: null);
    await c.load();

    expect(c.state.status, PagedStatus.erro);
    expect(c.state.error?.message, 'Sem conexão');
  });

  test('erro ao carregar mais mantém os itens e marca erro de página', () async {
    final c = PagedController<int, String?>(fetch: fetch, filtro: null, pageSize: 50);
    await c.load();
    falha = ApiError(status: 500, code: 'server_error', message: 'x');
    await c.loadMore();

    expect(c.state.status, PagedStatus.pronto);
    expect(c.state.items, hasLength(50));
    expect(c.state.loadMoreError, isNotNull);

    falha = null;
    await c.loadMore();
    expect(c.state.items, hasLength(100));
    expect(c.state.loadMoreError, isNull);
  });

  test('resposta antiga de um filtro anterior é descartada', () async {
    final lentas = <String?, Future<void>>{};
    Future<Paginated<int>> lento(String? f, int l, int o) async {
      await (lentas[f] ?? Future<void>.value());
      return fetch(f, l, o);
    }

    final c = PagedController<int, String?>(fetch: lento, filtro: null, pageSize: 50);
    final atraso = Future<void>.delayed(const Duration(milliseconds: 30));
    lentas[null] = atraso;
    final primeiro = c.load();
    await c.setFiltro('pares');
    await primeiro;

    expect(c.filtro, 'pares');
    expect(c.state.totalCount, 60);
  });
}
