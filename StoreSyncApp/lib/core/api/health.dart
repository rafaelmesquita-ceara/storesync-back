import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../prefs/app_prefs.dart';
import '../providers.dart';

/// Confere se há um StoreSync respondendo em [url] (`GET /health`), sem login.
///
/// Usa um cliente à parte porque o endereço pode ainda não estar salvo.
Future<bool> testarServidor(String url, {HttpClientAdapter? adapter}) async {
  final base = AppPrefs.normalizarUrl(url);
  if (base == null) return false;
  final dio = Dio(BaseOptions(baseUrl: base, connectTimeout: const Duration(seconds: 5), receiveTimeout: const Duration(seconds: 5)));
  if (adapter != null) dio.httpClientAdapter = adapter;
  try {
    final r = await dio.get<Object?>('/health');
    return r.statusCode == 200;
  } on DioException {
    return false;
  } finally {
    dio.close();
  }
}

/// O servidor configurado responde? (ponto verde/vermelho no login).
final servidorOnlineProvider = FutureProvider.autoDispose<bool>((ref) => testarServidor(ref.watch(apiUrlProvider), adapter: ref.read(httpAdapterProvider)));

/// "http://api.loja.com.br:5269" → "api.loja.com.br:5269".
String hostDe(String url) => url.replaceFirst(RegExp(r'^https?://'), '');
