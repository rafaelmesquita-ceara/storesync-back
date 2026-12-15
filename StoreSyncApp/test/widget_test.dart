import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:storesync_app/app.dart';
import 'package:storesync_app/core/api/api_client.dart';
import 'package:storesync_app/core/auth/token_store.dart';
import 'package:storesync_app/core/prefs/app_prefs.dart';
import 'package:storesync_app/core/providers.dart';

class _Saudavel implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async =>
      ResponseBody.fromString('{"status":"ok"}', 200, headers: {
        Headers.contentTypeHeader: ['application/json'],
      });

  @override
  void close({bool force = false}) {}
}

void main() {
  testWidgets('abre com a marca e confere a API', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = AppPrefs(await SharedPreferences.getInstance(), padraoApi: 'http://api');
    final api = ApiClient(baseUrl: 'http://api', tokens: MemoryTokenStore())
      ..dio.httpClientAdapter = _Saudavel();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        apiClientProvider.overrideWithValue(api),
      ],
      child: const StoreSyncApp(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('StoreSync'), findsOneWidget);
    expect(find.text('API conectada em http://api'), findsOneWidget);
  });
}
