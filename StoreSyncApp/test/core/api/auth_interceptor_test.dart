import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/core/api/api_client.dart';
import 'package:storesync_app/core/api/api_error.dart';
import 'package:storesync_app/core/auth/token_store.dart';

/// Adaptador falso: responde conforme a função [handler].
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);
  final ResponseBody Function(RequestOptions o) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    requests.add(o);
    return handler(o);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody json(int status, Object? body) => ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );

void main() {
  late MemoryTokenStore store;
  late int expirou;

  ApiClient cliente(FakeAdapter adapter) {
    final api = ApiClient(
      baseUrl: 'http://api',
      tokens: store,
      onSessionExpired: () => expirou++,
    );
    api.dio.httpClientAdapter = adapter;
    return api;
  }

  setUp(() {
    store = MemoryTokenStore();
    expirou = 0;
  });

  test('envia Bearer e Accept problem+json', () async {
    await store.save(const Tokens(access: 'A1', refresh: 'R1'));
    final adapter = FakeAdapter((_) => json(200, {'ok': true}));

    await cliente(adapter).get('/api/x');

    final h = adapter.requests.single.headers;
    expect(h['Authorization'], 'Bearer A1');
    expect(h['Accept'], 'application/problem+json');
  });

  test('401 renova o token uma vez e repete a requisição', () async {
    await store.save(const Tokens(access: 'velho', refresh: 'R1'));
    final adapter = FakeAdapter((o) {
      if (o.path == '/api/users/refresh') {
        expect(o.data, {'refreshToken': 'R1'});
        return json(200, {'token': 'novo', 'refreshToken': 'R2'});
      }
      return o.headers['Authorization'] == 'Bearer novo'
          ? json(200, {'ok': true})
          : json(401, {'code': 'unauthorized'});
    });

    final r = await cliente(adapter).get('/api/x');

    expect(r, {'ok': true});
    expect((await store.read())!.access, 'novo');
    expect((await store.read())!.refresh, 'R2');
    expect(adapter.requests.where((o) => o.path == '/api/users/refresh'), hasLength(1));
  });

  test('requisições simultâneas com 401 fazem um único refresh', () async {
    await store.save(const Tokens(access: 'velho', refresh: 'R1'));
    final adapter = FakeAdapter((o) {
      if (o.path == '/api/users/refresh') {
        return json(200, {'token': 'novo', 'refreshToken': 'R2'});
      }
      return o.headers['Authorization'] == 'Bearer novo'
          ? json(200, {'ok': true})
          : json(401, null);
    });
    final api = cliente(adapter);

    await Future.wait([api.get('/api/a'), api.get('/api/b'), api.get('/api/c')]);

    expect(adapter.requests.where((o) => o.path == '/api/users/refresh'), hasLength(1));
  });

  test('refresh recusado limpa a sessão e avisa', () async {
    await store.save(const Tokens(access: 'velho', refresh: 'R1'));
    final adapter = FakeAdapter((o) => json(401, {'code': 'unauthorized'}));

    await expectLater(cliente(adapter).get('/api/x'),
        throwsA(isA<ApiError>().having((e) => e.status, 'status', 401)));

    expect(await store.read(), isNull);
    expect(expirou, 1);
  });

  test('401 do login não tenta refresh', () async {
    final adapter = FakeAdapter((_) => json(401, {'detail': 'Login ou senha inválidos.', 'code': 'unauthorized'}));

    await expectLater(
        cliente(adapter).post('/api/users/login', data: {'login': 'a', 'password': 'b'}),
        throwsA(isA<ApiError>().having((e) => e.message, 'message', 'Login ou senha inválidos.')));

    expect(adapter.requests, hasLength(1));
    expect(expirou, 0);
  });

  test('erro de negócio vira ApiError com code', () async {
    await store.save(const Tokens(access: 'A1', refresh: 'R1'));
    final adapter = FakeAdapter((_) => json(409, {'detail': 'Cliente bloqueado.', 'code': 'client_blocked'}));

    await expectLater(cliente(adapter).post('/api/sales', data: {}),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'client_blocked')));
  });
}
