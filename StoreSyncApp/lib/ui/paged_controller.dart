import 'package:flutter/foundation.dart';

import '../core/api/api_error.dart';
import '../core/api/paginated.dart';

enum PagedStatus { carregando, pronto, vazio, erro }

@immutable
class PagedState<T> {
  const PagedState({
    this.status = PagedStatus.carregando,
    this.items = const [],
    this.totalCount = 0,
    this.error,
    this.loadingMore = false,
    this.loadMoreError,
  });

  final PagedStatus status;
  final List<T> items;
  final int totalCount;
  final ApiError? error;
  final bool loadingMore;
  final ApiError? loadMoreError;

  bool get hasMore => items.length < totalCount;

  PagedState<T> copyWith({
    PagedStatus? status,
    List<T>? items,
    int? totalCount,
    ApiError? error,
    bool? loadingMore,
    ApiError? loadMoreError,
    bool limparLoadMoreError = false,
  }) =>
      PagedState(
        status: status ?? this.status,
        items: items ?? this.items,
        totalCount: totalCount ?? this.totalCount,
        error: error,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreError: limparLoadMoreError ? null : (loadMoreError ?? this.loadMoreError),
      );
}

typedef PageFetcher<T, F> = Future<Paginated<T>> Function(F filtro, int limit, int offset);

/// Lista paginada com filtro: busca + chips + rolagem infinita (HANDOFF §3.4).
///
/// Trocar o filtro recomeça do zero; respostas de um filtro anterior são descartadas.
class PagedController<T, F> extends ChangeNotifier {
  PagedController({required this._fetch, required this._filtro, this.pageSize = 30});

  final PageFetcher<T, F> _fetch;
  final int pageSize;
  F _filtro;
  int _geracao = 0;
  PagedState<T> _state = PagedState<T>();
  bool _disposed = false;
  bool _iniciado = false;

  F get filtro => _filtro;
  PagedState<T> get state => _state;

  void _set(PagedState<T> s) {
    if (_disposed) return;
    _state = s;
    notifyListeners();
  }

  static ApiError _erro(Object e) =>
      e is ApiError ? e : ApiError(status: 0, code: 'unknown', message: 'Algo deu errado. Tente novamente.');

  /// Primeira página (ou recarregar).
  Future<void> load() async {
    _iniciado = true;
    final g = ++_geracao;
    _set(PagedState<T>(items: _state.status == PagedStatus.pronto ? _state.items : const []));
    try {
      final p = await _fetch(_filtro, pageSize, 0);
      if (g != _geracao) return;
      _set(PagedState<T>(
        status: p.items.isEmpty ? PagedStatus.vazio : PagedStatus.pronto,
        items: p.items,
        totalCount: p.totalCount,
      ));
    } catch (e) {
      if (g != _geracao) return;
      _set(PagedState<T>(status: PagedStatus.erro, error: _erro(e)));
    }
  }

  Future<void> refresh() => load();

  /// Carrega a primeira página só se ninguém carregou ainda.
  Future<void> ensureLoaded() async {
    if (!_iniciado) await load();
  }

  Future<void> setFiltro(F filtro) {
    _filtro = filtro;
    _state = PagedState<T>();
    return load();
  }

  Future<void> loadMore() async {
    final s = _state;
    if (s.status != PagedStatus.pronto || s.loadingMore || !s.hasMore) return;
    final g = _geracao;
    _set(s.copyWith(loadingMore: true, limparLoadMoreError: true));
    try {
      final p = await _fetch(_filtro, pageSize, s.items.length);
      if (g != _geracao) return;
      _set(_state.copyWith(
        items: [..._state.items, ...p.items],
        totalCount: p.totalCount,
        loadingMore: false,
      ));
    } catch (e) {
      if (g != _geracao) return;
      _set(_state.copyWith(loadingMore: false, loadMoreError: _erro(e)));
    }
  }

  /// Atualiza um item na lista sem recarregar (depois de editar no detalhe).
  void replaceWhere(bool Function(T) test, T novo) {
    _set(_state.copyWith(items: [for (final i in _state.items) test(i) ? novo : i]));
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
