import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/db_key_store.dart';
import 'package:sqlite3/sqlite3.dart';

/// DB-01 on a real Android device/emulator (SQLCipher is Android-only):
/// `flutter test integration_test/db_encryption_test.dart`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('database file is not readable as plain SQLite', (_) async {
    final dir = await Directory.systemTemp.createTemp('parchi_enc');
    Future<Directory> where() async => dir;
    final keys = DbKeyStore();

    final db = await openEncryptedDatabase(keys: keys, directory: where);
    await db.customStatement('CREATE TABLE secret (v TEXT)');
    await db.customStatement("INSERT INTO secret VALUES ('Ayesha 0300')");
    await db.close();

    final file = File(await databasePath(directory: where));
    final bytes = file.readAsBytesSync();
    final header = String.fromCharCodes(bytes.take(15));
    expect(header, isNot('SQLite format 3'));
    expect(String.fromCharCodes(bytes).contains('Ayesha 0300'), isFalse);

    // Opening without the key must fail.
    final plain = sqlite3.open(file.path);
    expect(() => plain.select('SELECT * FROM secret'), throwsA(anything));
    plain.dispose();

    // And the right key opens it again.
    final reopened = await openEncryptedDatabase(keys: keys, directory: where);
    final rows = await reopened.customSelect('SELECT v FROM secret').get();
    expect(rows.single.read<String>('v'), 'Ayesha 0300');
    await wipeLocalData(db: reopened, keys: keys, directory: where);
  });
}
