import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/db_key_store.dart';

/// Holds the open encrypted database. Swappable so sign-out can wipe it and
/// start a fresh, empty one (AUTH-05); everything that watches
/// [appDatabaseProvider] then rebuilds against the new instance.
class DatabaseController extends Notifier<AppDatabase> {
  DatabaseController([AppDatabase? initial]) : _initial = initial;

  final AppDatabase? _initial;

  @override
  AppDatabase build() =>
      _initial ??
      (throw UnimplementedError('appDatabaseProvider not overridden'));

  /// Closes and deletes the database and its key, then opens a new one
  /// with a new key.
  Future<void> wipeAndReopen({
    Future<AppDatabase> Function()? open,
    Future<void> Function(AppDatabase db)? wipe,
  }) async {
    final keys = ref.read(dbKeyStoreProvider);
    await (wipe ?? (db) => wipeLocalData(db: db, keys: keys))(state);
    state = await (open ?? () => openEncryptedDatabase(keys: keys))();
  }
}

/// Opened in `bootstrap()` (`overrideWith(() => DatabaseController(db))`);
/// tests pass an in-memory database the same way.
final appDatabaseProvider = NotifierProvider<DatabaseController, AppDatabase>(
  DatabaseController.new,
);

final dbKeyStoreProvider = Provider<DbKeyStore>((ref) => DbKeyStore());
