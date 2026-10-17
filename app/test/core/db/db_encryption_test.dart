import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/db_key_store.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('DbKeyStore', () {
    test('generates a 256-bit hex key once and reuses it', () async {
      final keys = DbKeyStore();
      final first = await keys.getOrCreate();
      expect(first, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(await keys.getOrCreate(), first);
      expect(await DbKeyStore().getOrCreate(), first, reason: 'persisted');
    });

    test('keys differ between installs', () async {
      final a = await DbKeyStore().getOrCreate();
      FlutterSecureStorage.setMockInitialValues({});
      final b = await DbKeyStore().getOrCreate();
      expect(a, isNot(b));
    });

    test('replaces a corrupted stored key', () async {
      FlutterSecureStorage.setMockInitialValues({
        DbKeyStore.storageKey: 'not-a-key',
      });
      expect(
        await DbKeyStore().getOrCreate(),
        matches(RegExp(r'^[0-9a-f]{64}$')),
      );
    });

    test('delete removes the key', () async {
      final keys = DbKeyStore();
      final before = await keys.getOrCreate();
      await keys.delete();
      expect(await keys.getOrCreate(), isNot(before));
    });
  });

  test('refuses to open when SQLCipher is not the loaded SQLite', () {
    // Host tests run on plain SQLite: the guard must throw, never fall back
    // to an unencrypted database. Encryption itself is verified on device
    // (integration_test/db_encryption_test.dart).
    final db = sqlite3.openInMemory();
    addTearDown(db.dispose);
    expect(() => applyKey(db, 'a' * 64), throwsStateError);
  });

  test('wipeLocalData closes the DB, deletes files and the key', () async {
    final dir = await Directory.systemTemp.createTemp('parchi_wipe');
    addTearDown(() => dir.delete(recursive: true));
    Future<Directory> where() async => dir;

    final keys = DbKeyStore();
    await keys.getOrCreate();
    final path = await databasePath(directory: where);
    final db = AppDatabase(NativeDatabase(File(path)));
    await db.customStatement('CREATE TABLE t (x INTEGER)');
    expect(File(path).existsSync(), isTrue);

    await wipeLocalData(db: db, keys: keys, directory: where);

    expect(File(path).existsSync(), isFalse);
    expect(dir.listSync(), isEmpty);
    expect(
      await const FlutterSecureStorage().read(key: DbKeyStore.storageKey),
      isNull,
    );
  });
}
