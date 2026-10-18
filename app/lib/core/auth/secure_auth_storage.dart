import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase session persisted in Android Keystore-backed secure storage
/// instead of SharedPreferences (SEC §2, AUTH-01). Tokens are never logged.
class SecureSessionStorage extends LocalStorage {
  const SecureSessionStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const sessionKey = 'auth.session.v1';

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() => _storage.containsKey(key: sessionKey);

  @override
  Future<String?> accessToken() => _storage.read(key: sessionKey);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: sessionKey, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => _storage.delete(key: sessionKey);
}

/// PKCE code verifiers (email reset / OAuth deep links), also kept out of
/// SharedPreferences.
class SecurePkceStorage extends GotrueAsyncStorage {
  const SecurePkceStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const prefix = 'auth.pkce.';

  @override
  Future<String?> getItem({required String key}) =>
      _storage.read(key: '$prefix$key');

  @override
  Future<void> setItem({required String key, required String value}) =>
      _storage.write(key: '$prefix$key', value: value);

  @override
  Future<void> removeItem({required String key}) =>
      _storage.delete(key: '$prefix$key');

  /// Removes every PKCE entry (sign-out, AUTH-05).
  Future<void> clear() async {
    // Copy the keys first: readAll() may return a live map.
    final keys = (await _storage.readAll()).keys
        .where((k) => k.startsWith(prefix))
        .toList();
    for (final key in keys) {
      await _storage.delete(key: key);
    }
  }
}
