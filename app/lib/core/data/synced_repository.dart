import 'package:drift/drift.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/full_row.dart';
import 'package:parchi/core/db/outbox_dao.dart';
import 'package:parchi/core/db/tables/synced_tables.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/synced_model.dart';

/// Thrown when a write targets another business than the current one.
class WrongBusinessException implements Exception {
  const WrongBusinessException();
  @override
  String toString() =>
      'WrongBusinessException: row belongs to another '
      'business';
}

/// Base for every synced repository (ARCH §5 Push 1, DB-03).
///
/// - Writes stamp `updated_at`, write the row and append an outbox entry in
///   **one transaction**; [afterWrite] runs inside it too.
/// - Reads only see live rows (`deleted_at IS NULL`) of [businessId].
///
/// Subclasses supply the table and the three mappings.
abstract class SyncedRepository<
  T extends SyncedColumns,
  R extends DataClass,
  M extends SyncedModel
> {
  SyncedRepository(
    this.db, {
    required this.businessId,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       outbox = OutboxDao(db);

  final AppDatabase db;
  final String businessId;
  final OutboxDao outbox;
  final DateTime Function() _clock;

  TableInfo<T, R> get table;
  Insertable<R> toRow(M model);
  M toDomain(R row);
  Map<String, Object?> toWire(M model);

  /// Returns [model] with new timestamps (freezed `copyWith`).
  M stamp(M model, {required DateTime updatedAt, DateTime? deletedAt});

  /// The tenant column: `business_id`, or `id` for `businesses`.
  Expression<String> scopeOf(T t) => (t as BusinessScoped).businessId;

  /// Hook inside the write transaction (e.g. recompute cached values).
  Future<void> afterWrite(M model) async {}

  String get tableName => table.actualTableName;

  DateTime now() => _clock().toUtc();

  /// Live rows of the current business.
  SimpleSelectStatement<T, R> live() =>
      db.select(table)
        ..where((t) => t.deletedAt.isNull() & scopeOf(t).equals(businessId));

  Future<M?> getById(String id) async {
    final row = await (live()..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : toDomain(row);
  }

  Stream<M?> watchById(String id) => (live()..where((t) => t.id.equals(id)))
      .watchSingleOrNull()
      .map((r) => r == null ? null : toDomain(r));

  Future<List<M>> getAll() async => (await live().get()).map(toDomain).toList();

  /// Reactive list; [order] defaults to newest first by `created_at`.
  Stream<List<M>> watchAll({List<OrderClauseGenerator<T>>? order}) =>
      (live()..orderBy(order ?? [(t) => OrderingTerm.desc(t.createdAt)]))
          .watch()
          .map((rows) => rows.map(toDomain).toList());

  /// Inserts or updates [model] and queues it for push.
  Future<M> upsert(M model) {
    if (model.businessId != businessId) {
      throw const WrongBusinessException();
    }
    return db.transaction(() async {
      final stamped = stamp(
        model,
        updatedAt: now(),
        deletedAt: model.deletedAt,
      );
      await db.into(table).insertOnConflictUpdate(fullRow(toRow(stamped)));
      await outbox.add(
        table: tableName,
        rowId: stamped.id,
        op: OutboxOp.upsert,
        payload: toWire(stamped),
        now: stamped.updatedAt,
      );
      await afterWrite(stamped);
      return stamped;
    });
  }

  /// Tombstones the row so the deletion syncs. No-op if already gone.
  Future<void> softDelete(String id) => db.transaction(() async {
    final current = await getById(id);
    if (current == null) return;
    final t = now();
    final deleted = stamp(current, updatedAt: t, deletedAt: t);
    await (db.update(
      table,
    )..where((r) => r.id.equals(id))).write(toRow(deleted));
    await outbox.add(
      table: tableName,
      rowId: id,
      op: OutboxOp.delete,
      payload: toWire(deleted),
      now: t,
    );
    await afterWrite(deleted);
  });
}
