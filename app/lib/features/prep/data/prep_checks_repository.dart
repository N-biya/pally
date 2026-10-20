import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show StreamProviderFamily;
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';

/// Ticked-off prep lines per day (PRP-4). Local only: a kitchen checklist
/// for this phone, never synced (ARCH §5).
class PrepChecksRepository {
  PrepChecksRepository(this._db);

  final AppDatabase _db;

  /// Keys of the lines ticked on [day].
  Stream<Set<String>> watch(DateTime day) =>
      (_db.select(_db.prepChecks)
            ..where((c) => c.date.equalsValue(day) & c.checked.equals(true)))
          .watch()
          .map((rows) => {for (final r in rows) r.productKey});

  Future<void> set(DateTime day, String key, {required bool checked}) => _db
      .into(_db.prepChecks)
      .insertOnConflictUpdate(
        PrepChecksCompanion.insert(
          date: day,
          productKey: key,
          checked: Value(checked),
        ),
      );
}

final prepChecksRepositoryProvider = Provider<PrepChecksRepository>(
  (ref) => PrepChecksRepository(ref.watch(appDatabaseProvider)),
);

final StreamProviderFamily<Set<String>, DateTime> prepChecksProvider =
    StreamProvider.family(
      (ref, day) => ref.watch(prepChecksRepositoryProvider).watch(day),
    );
