import 'package:drift/drift.dart';

part 'app_database.g.dart';

/// The local, encrypted source of truth (ARCH §4.2). Open it with
/// `openEncryptedDatabase`; tests pass an in-memory executor.
@DriftDatabase()
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;
}
