import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Session {
  static const client = String.fromEnvironment('ENTRA_CLIENT');
  static const discovery = String.fromEnvironment('ENTRA_DISCOVERY');
  static const scope = String.fromEnvironment('ENTRA_SCOPE');
  static const redirect = 'pl.goodhood.app://oauthredirect';
  static const _auth = FlutterAppAuth();
  static const _storage = FlutterSecureStorage();
  static const _refreshKey = 'goodhood-entra-refresh';

  String? _access;
  String? _refresh;
  DateTime? _expires;
  Future<String?>? _refreshing;
  bool demo = false;
  bool get configured =>
      client.isNotEmpty && discovery.isNotEmpty && scope.isNotEmpty;

  Future<void> restore() async {
    if (configured) _refresh = await _storage.read(key: _refreshKey);
  }

  Future<void> signIn() async {
    if (!configured) {
      throw StateError('Heimsmak sign-in is not configured in this build.');
    }
    final result = await _auth.authorizeAndExchangeCode(
      AuthorizationTokenRequest(
        client,
        redirect,
        discoveryUrl: discovery,
        scopes: ['openid', 'profile', 'offline_access', scope],
      ),
    );
    final token = result.accessToken;
    if (token == null) {
      throw StateError('Sign-in did not return an access token.');
    }
    await _set(
      token,
      result.refreshToken,
      result.accessTokenExpirationDateTime,
    );
  }

  Future<void> _set(String access, String? refresh, DateTime? expires) async {
    if (refresh == null) {
      await _storage.delete(key: _refreshKey);
    } else {
      await _storage.write(key: _refreshKey, value: refresh);
    }
    demo = false;
    _access = access;
    _refresh = refresh;
    _expires = expires;
  }

  Future<String?> token() {
    if (demo ||
        _access != null &&
            (_expires?.isAfter(
                  DateTime.now().add(const Duration(minutes: 1)),
                ) ??
                true)) {
      return Future.value(_access);
    }
    if (_refresh == null) return Future.value(null);
    return _refreshing ??= _renew().whenComplete(() => _refreshing = null);
  }

  Future<String?> _renew() async {
    final refresh = _refresh!;
    final result = await _auth.token(
      TokenRequest(
        client,
        redirect,
        discoveryUrl: discovery,
        refreshToken: refresh,
        scopes: ['openid', 'profile', 'offline_access', scope],
      ),
    );
    if (result.accessToken == null) {
      throw StateError('Your session expired. Please sign in again.');
    }
    if (demo || _refresh != refresh) return null;
    await _set(
      result.accessToken!,
      result.refreshToken ?? refresh,
      result.accessTokenExpirationDateTime,
    );
    return _access;
  }

  Future<void> enterDemo(String access) async {
    await signOut();
    _access = access;
    demo = true;
  }

  Future<void> signOut() async {
    demo = false;
    _access = _refresh = null;
    _expires = null;
    await _storage.delete(key: _refreshKey);
  }
}
