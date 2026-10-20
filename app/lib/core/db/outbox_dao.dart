import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/tables/local_tables.dart';
import 'package:parchi/core/models/enums.dart';

part 'outbox_dao.g.dart';

/// Pending pushes (ARCH §5). Writers append; SYNC tickets drain.
@DriftAccessor(tables: [Outbox])
class OutboxDao extends DatabaseAccessor<AppDatabase> with _$OutboxDaoMixin {
  OutboxDao(super.attachedDatabase);

  Future<int> add({
    required String table,
    required String rowId,
    required OutboxOp op,
    required Map<String, Object?> payload,
    required DateTime now,
  }) => into(outbox).insert(
    OutboxCompanion.insert(
      targetTable: table,
      rowId: rowId,
      op: op,
      payloadJson: jsonEncode(payload),
      createdAt: now,
    ),
  );

  /// All entries in creation (push) order.
  Future<List<OutboxEntry>> pending() =>
      (select(outbox)..orderBy([(o) => OrderingTerm.asc(o.id)])).get();

  /// Entries push may send (not rejected), in creation order.
  Future<List<OutboxEntry>> pushable({int limit = 500}) =>
      (select(outbox)
            ..where((o) => o.failed.equals(false))
            ..orderBy([(o) => OrderingTerm.asc(o.id)])
            ..limit(limit))
          .get();

  Future<void> remove(Iterable<int> ids) =>
      (delete(outbox)..where((o) => o.id.isIn(ids))).go();

  /// Transient failure: count the attempt and wait until [next].
  Future<void> backOff(
    Iterable<OutboxEntry> entries, {
    required DateTime next,
    required String error,
  }) => batch((b) {
    for (final e in entries) {
      b.update(
        outbox,
        OutboxCompanion(
          attempts: Value(e.attempts + 1),
          nextAttemptAt: Value(next),
          lastError: Value(error),
        ),
        where: (o) => o.id.equals(e.id),
      );
    }
  });

  /// The server rejected these rows: park them for Settings → Sync.
  Future<void> markFailed(Iterable<int> ids, String error) =>
      (update(outbox)..where((o) => o.id.isIn(ids))).write(
        OutboxCompanion(failed: const Value(true), lastError: Value(error)),
      );

  /// Rejected entries, oldest first.
  Stream<List<OutboxEntry>> watchFailed() =>
      (select(outbox)
            ..where((o) => o.failed.equals(true))
            ..orderBy([(o) => OrderingTerm.asc(o.id)]))
          .watch();

  /// "Retry" in Settings → Sync: back into the push queue, now.
  Future<void> retry(Iterable<int> ids) =>
      (update(outbox)..where((o) => o.id.isIn(ids))).write(
        const OutboxCompanion(
          failed: Value(false),
          attempts: Value(0),
          nextAttemptAt: Value(null),
          lastError: Value(null),
        ),
      );

  /// Whether [rowId] has unpushed local edits (pull must not overwrite).
  Future<bool> hasPending(String table, String rowId) async =>
      (await (select(outbox)
            ..where((o) => o.targetTable.equals(table) & o.rowId.equals(rowId))
            ..limit(1))
          .getSingleOrNull()) !=
      null;

  Stream<int> watchCount() {
    final count = outbox.id.count();
    return (selectOnly(
      outbox,
    )..addColumns([count])).map((r) => r.read(count) ?? 0).watchSingle();
  }
}
