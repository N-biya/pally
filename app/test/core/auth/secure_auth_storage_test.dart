import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/auth/secure_auth_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  group('SecureSessionStorage', () {
    const storage = SecureSessionStorage();
    const session = '{"access_token":"t","refresh_token":"r"}';

    test('persists, reads and removes the session', () async {
      await storage.initialize();
      expect(await storage.hasAccessToken(), isFalse);

      await storage.persistSession(session);
      expect(await storage.hasAccessToken(), isTrue);
      expect(await storage.accessToken(), session);

      await storage.removePersistedSession();
      expect(await storage.hasAccessToken(), isFalse);
      expect(await storage.accessToken(), isNull);
    });

    test('lives in secure storage, not SharedPreferences', () async {
      await storage.persistSession(session);
      expect(
        await const FlutterSecureStorage().read(
          key: SecureSessionStorage.sessionKey,
        ),
        session,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), isEmpty);
    });
  });

  group('SecurePkceStorage', () {
    const pkce = SecurePkceStorage();

    test('set, get, remove by key', () async {
      await pkce.setItem(key: 'verifier', value: 'abc');
      expect(await pkce.getItem(key: 'verifier'), 'abc');
      await pkce.removeItem(key: 'verifier');
      expect(await pkce.getItem(key: 'verifier'), isNull);
    });

    test('clear removes only PKCE entries', () async {
      const secure = FlutterSecureStorage();
      await secure.write(key: 'db.key.v1', value: 'keep');
      await pkce.setItem(key: 'a', value: '1');
      await pkce.setItem(key: 'b', value: '2');

      await pkce.clear();

      expect(await pkce.getItem(key: 'a'), isNull);
      expect(await pkce.getItem(key: 'b'), isNull);
      expect(await secure.read(key: 'db.key.v1'), 'keep');
    });
  });
}
