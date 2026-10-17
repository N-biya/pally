import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_key_store.dart';

/// Opened once in `bootstrap()` and overridden there; tests override with
/// `inMemoryDatabase()`.
final appDatabaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('appDatabaseProvider not overridden'),
);

final dbKeyStoreProvider = Provider<DbKeyStore>((ref) => DbKeyStore());
