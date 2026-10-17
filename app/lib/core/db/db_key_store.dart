import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Holds the SQLCipher key in Android Keystore-backed secure storage
/// (SEC §7). The key never leaves the device and is never logged.
class DbKeyStore {
  DbKeyStore({FlutterSecureStorage? storage, Random? random})
    : _storage = storage ?? const FlutterSecureStorage(),
      _random = random ?? Random.secure();

  final FlutterSecureStorage _storage;
  final Random _random;

  static const storageKey = 'db.key.v1';

  /// 256-bit key length in bytes.
  static const keyBytes = 32;

  /// Returns the stored key, generating and saving one on first run.
  /// The key is 64 lowercase hex characters (32 random bytes).
  Future<String> getOrCreate() async {
    final existing = await _storage.read(key: storageKey);
    if (existing != null && _isValid(existing)) return existing;
    final key = [
      for (var i = 0; i < keyBytes; i++)
        _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    await _storage.write(key: storageKey, value: key);
    return key;
  }

  Future<void> delete() => _storage.delete(key: storageKey);

  static bool _isValid(String key) => RegExp(r'^[0-9a-f]{64}$').hasMatch(key);
}
