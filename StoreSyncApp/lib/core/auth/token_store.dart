import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Tokens {
  const Tokens({required this.access, required this.refresh});
  final String access;
  final String refresh;
}

/// Onde os tokens ficam guardados entre aberturas do app.
abstract class TokenStore {
  Future<Tokens?> read();
  Future<void> save(Tokens tokens);
  Future<void> clear();
}

/// Armazenamento seguro do sistema (Keystore no Android).
class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage]) : _s = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _s;
  static const _kAccess = 'ss_access';
  static const _kRefresh = 'ss_refresh';

  @override
  Future<Tokens?> read() async {
    final a = await _s.read(key: _kAccess);
    final r = await _s.read(key: _kRefresh);
    return (a == null || r == null) ? null : Tokens(access: a, refresh: r);
  }

  @override
  Future<void> save(Tokens t) async {
    await _s.write(key: _kAccess, value: t.access);
    await _s.write(key: _kRefresh, value: t.refresh);
  }

  @override
  Future<void> clear() async {
    await _s.delete(key: _kAccess);
    await _s.delete(key: _kRefresh);
  }
}

/// Em memória (testes).
class MemoryTokenStore implements TokenStore {
  Tokens? _t;

  @override
  Future<Tokens?> read() async => _t;

  @override
  Future<void> save(Tokens tokens) async => _t = tokens;

  @override
  Future<void> clear() async => _t = null;
}
