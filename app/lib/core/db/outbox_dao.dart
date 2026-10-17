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
