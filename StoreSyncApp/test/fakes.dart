import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:storesync_app/app.dart';
import 'package:storesync_app/core/auth/token_store.dart';
import 'package:storesync_app/core/prefs/app_prefs.dart';
import 'package:storesync_app/core/providers.dart';

typedef FakeHandler = Object? Function(RequestOptions o);

/// Resposta com status diferente de 200 (ou corpo vazio).
class Resp {
  const Resp(this.status, [this.body]);
  final int status;
  final Object? body;
}

/// Erro de rede (sem resposta).
class SemRede {
  const SemRede();
}

/// API falsa por rota: `'GET /api/users/me': (o) => {...}`.
///
/// O handler devolve o corpo (200), um [Resp] ou [SemRede]. Rota sem handler → 404.
class FakeApi implements HttpClientAdapter {
  FakeApi([Map<String, FakeHandler>? rotas]) : rotas = {...?rotas};

  final Map<String, FakeHandler> rotas;
  final List<RequestOptions> requests = [];

  /// Rotas com id no caminho: chamado quando nenhuma rota exata atende (devolva null para 404).
  FakeHandler? outras;

  void on(String rota, FakeHandler h) => rotas[rota] = h;

  /// Requisições feitas a uma rota ("POST /api/users/login").
  List<RequestOptions> chamadas(String rota) =>
      requests.where((o) => '${o.method} ${Uri.parse(o.uri.toString()).path}' == rota).toList();

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    requests.add(o);
    final h = rotas['${o.method} ${o.uri.path}'];
    final r = h?.call(o) ?? outras?.call(o) ?? const Resp(404, {'title': 'Não encontrado', 'status': 404, 'code': 'not_found'});
    if (r is SemRede) throw DioException.connectionError(requestOptions: o, reason: 'sem rede');
    final status = r is Resp ? r.status : 200;
    final body = r is Resp ? r.body : r;
    return ResponseBody.fromString(body == null ? '' : jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [status >= 400 ? 'application/problem+json' : 'application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> problema(int status, String code, String detail, {String? field}) => {
      'title': 'Erro',
      'status': status,
      'detail': detail,
      'code': code,
      'field': ?field,
    };

/// Overrides comuns: preferências em memória, tokens em memória e a API falsa.
Future<List<Override>> overridesDeTeste({
  required FakeApi api,
  TokenStore? tokens,
  Map<String, Object> prefs = const {},
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = AppPrefs(await SharedPreferences.getInstance(), padraoApi: 'http://api');
  return [
    prefsProvider.overrideWithValue(p),
    tokenStoreProvider.overrideWithValue(tokens ?? MemoryTokenStore()),
    httpAdapterProvider.overrideWithValue(api),
    leitorCodigoProvider.overrideWithValue(false),
  ];
}

/// Abre o app inteiro (rotas, sessão) com a API falsa.
Future<ProviderContainer> pumpApp(
  WidgetTester t, {
  required FakeApi api,
  TokenStore? tokens,
  Map<String, Object> prefs = const {},
  Size size = const Size(420, 880),
  List<Override> overrides = const [],
}) async {
  await initializeDateFormatting('pt_BR');
  t.view.physicalSize = size * t.view.devicePixelRatio;
  addTearDown(t.view.resetPhysicalSize);
  final container = ProviderContainer(
    retry: semRetentativa,
    overrides: [...await overridesDeTeste(api: api, tokens: tokens, prefs: prefs), ...overrides],
  );
  addTearDown(container.dispose);
  await t.pumpWidget(UncontrolledProviderScope(container: container, child: const StoreSyncApp()));
  await t.pumpAndSettle();
  return container;
}
