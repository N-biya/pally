import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_key_store.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart' show Database;

const _fileName = 'parchi.db';

/// Opens the app database encrypted with SQLCipher (SEC §7). The key comes
/// from [keys] (generated on first run). Refuses to open if SQLCipher is not
/// the loaded SQLite, so data is never silently written unencrypted.
Future<AppDatabase> openEncryptedDatabase({
  required DbKeyStore keys,
  Future<Directory> Function() directory = getApplicationSupportDirectory,
}) async {
  if (Platform.isAndroid) {
    await applyWorkaroundToOpenSqlCipherOnOldAndroidVersions();
  }
  final key = await keys.getOrCreate();
  final file = File(p.join((await directory()).path, _fileName));
  return AppDatabase(
    NativeDatabase.createInBackground(
      file,
      isolateSetup: _useSqlCipher,
      setup: (db) => applyKey(db, key),
    ),
  );
}

/// Runs in the database isolate: load SQLCipher instead of plain SQLite.
void _useSqlCipher() {
  open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
}

/// Sets the raw 256-bit key and checks SQLCipher is active. Must run before
/// any other statement on the connection.
@visibleForTesting
void applyKey(Database db, String hexKey) {
  assert(RegExp(r'^[0-9a-f]{64}$').hasMatch(hexKey), 'bad key format');
  final cipher = db.select('PRAGMA cipher_version;');
  if (cipher.isEmpty) {
    throw StateError('SQLCipher is not available; refusing to open the DB.');
  }
  db
    ..execute("PRAGMA key = \"x'$hexKey'\";")
    // Fails here if the key is wrong or the file is not a SQLCipher DB.
    ..execute('SELECT count(*) FROM sqlite_master;');
}

/// Signs-out cleanup (SEC §7, AUTH-05): closes [db], deletes the database
/// file (and WAL/SHM journals) and the key.
Future<void> wipeLocalData({
  required AppDatabase db,
  required DbKeyStore keys,
  Future<Directory> Function() directory = getApplicationSupportDirectory,
}) async {
  await db.close();
  final base = p.join((await directory()).path, _fileName);
  for (final suffix in ['', '-wal', '-shm', '-journal']) {
    final f = File('$base$suffix');
    if (f.existsSync()) await f.delete();
  }
  await keys.delete();
}

/// Path of the database file, for tests and diagnostics.
@visibleForTesting
Future<String> databasePath({
  Future<Directory> Function() directory = getApplicationSupportDirectory,
}) async => p.join((await directory()).path, _fileName);

/// For unit tests: an unencrypted in-memory database.
@visibleForTesting
AppDatabase inMemoryDatabase() => AppDatabase(NativeDatabase.memory());
