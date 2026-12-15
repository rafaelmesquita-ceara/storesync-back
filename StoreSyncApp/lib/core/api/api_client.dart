import 'dart:async';

import 'package:dio/dio.dart';

import '../auth/token_store.dart';
import 'api_error.dart';

/// Cliente HTTP do app.
///
/// - Sempre pede ProblemDetails (`Accept: application/problem+json`).
/// - Envia o token; num 401, renova uma única vez (requisições simultâneas esperam
///   o mesmo refresh) e repete. Se o refresh falhar, limpa a sessão e chama
///   [onSessionExpired].
/// - Toda falha sai como [ApiError].
class ApiClient {
  ApiClient({
    required String baseUrl,
    required this.tokens,
    this.onSessionExpired,
  }) : dio = Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 30),
          headers: {'Accept': 'application/problem+json'},
        )) {
    dio.interceptors.add(InterceptorsWrapper(onRequest: _onRequest, onError: _onError));
  }

  final Dio dio;
  final TokenStore tokens;
  final void Function()? onSessionExpired;

  static const _semRefresh = {'/api/users/login', '/api/users/refresh', '/api/users/logout'};
  static const _retentado = 'ss_retry';

  Future<Tokens?>? _refreshing;

  String get baseUrl => dio.options.baseUrl;
  set baseUrl(String url) => dio.options.baseUrl = url;

  // ── Verbos ─────────────────────────────────────────────────────────

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _call(() => dio.get(path, queryParameters: _limpa(query)));

  Future<dynamic> post(String path, {Object? data, Map<String, dynamic>? query}) =>
      _call(() => dio.post(path, data: data, queryParameters: _limpa(query)));

  Future<dynamic> put(String path, {Object? data}) => _call(() => dio.put(path, data: data));

  Future<dynamic> delete(String path) => _call(() => dio.delete(path));

  /// Arquivo (PDF/CSV): devolve bytes e o nome sugerido pelo servidor.
  Future<({List<int> bytes, String? fileName})> download(String path, {Map<String, dynamic>? query}) async {
    final r = await _raw(() => dio.get<List<int>>(path,
        queryParameters: _limpa(query), options: Options(responseType: ResponseType.bytes)));
    final cd = r.headers.value('content-disposition');
    final nome = cd == null ? null : RegExp(r'filename="?([^";]+)"?').firstMatch(cd)?.group(1);
    return (bytes: r.data ?? const <int>[], fileName: nome);
  }

  Future<dynamic> _call(Future<Response<dynamic>> Function() f) async => (await _raw(f)).data;

  Future<Response<T>> _raw<T>(Future<Response<T>> Function() f) async {
    try {
      return await f();
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// Remove nulos e listas vazias; listas viram parâmetros repetidos (`status=1&status=3`).
  static Map<String, dynamic>? _limpa(Map<String, dynamic>? q) {
    if (q == null) return null;
    final m = <String, dynamic>{};
    q.forEach((k, v) {
      if (v == null) return;
      if (v is Iterable && v.isEmpty) return;
      if (v is String && v.isEmpty) return;
      m[k] = v is DateTime ? v.toIso8601String() : v;
    });
    return m;
  }

  // ── Interceptor ────────────────────────────────────────────────────

  Future<void> _onRequest(RequestOptions o, RequestInterceptorHandler h) async {
    o.listFormat = ListFormat.multi;
    if (!_semRefresh.contains(o.path)) {
      final t = await tokens.read();
      if (t != null) o.headers['Authorization'] = 'Bearer ${t.access}';
    }
    h.next(o);
  }

  Future<void> _onError(DioException e, ErrorInterceptorHandler h) async {
    final o = e.requestOptions;
    final podeRenovar = e.response?.statusCode == 401 &&
        !_semRefresh.contains(o.path) &&
        o.extra[_retentado] != true;

    if (!podeRenovar) return h.next(e);

    final novo = await _renovar();
    if (novo == null) return h.next(e);

    try {
      o.extra[_retentado] = true;
      o.headers['Authorization'] = 'Bearer ${novo.access}';
      h.resolve(await dio.fetch(o));
    } on DioException catch (e2) {
      h.next(e2);
    }
  }

  Future<Tokens?> _renovar() {
    return _refreshing ??= () async {
      try {
        final atual = await tokens.read();
        if (atual == null) {
          onSessionExpired?.call();
          return null;
        }
        final r = await dio.post('/api/users/refresh', data: {'refreshToken': atual.refresh});
        final data = r.data as Map<String, dynamic>;
        final novo = Tokens(access: data['token'] as String, refresh: data['refreshToken'] as String);
        await tokens.save(novo);
        return novo;
      } catch (_) {
        await tokens.clear();
        onSessionExpired?.call();
        return null;
      } finally {
        // Libera para o próximo ciclo depois que todos os que esperavam receberem o resultado.
        scheduleMicrotask(() => _refreshing = null);
      }
    }();
  }
}
