import 'package:drift/drift.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/full_row.dart';
import 'package:parchi/core/db/mappers/business_mappers.dart';
import 'package:parchi/core/db/mappers/catalog_mappers.dart';
import 'package:parchi/core/db/mappers/customer_mappers.dart';
import 'package:parchi/core/db/mappers/expense_mappers.dart';
import 'package:parchi/core/db/mappers/order_mappers.dart';
import 'package:parchi/core/db/mappers/payment_messaging_mappers.dart';
import 'package:parchi/core/db/mappers/recipe_mappers.dart';
import 'package:parchi/core/db/mappers/wire_base.dart';
import 'package:parchi/core/db/outbox_dao.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/core/sync/sync_remote.dart';

/// Rows per pull request (ARCH §5).
const pullPageSize = 500;

/// What one pull did.
typedef PullReport = ({int applied, int skipped});

/// Brings server changes down (SYNC-02, ARCH §5 Pull).
///
/// Tables go in dependency order. Each keeps a cursor (the newest
/// `server_updated_at` seen) and pages from it, inclusive: a row seen
/// twice is harmless, a row skipped at a page boundary would be lost. A
/// row is applied only if it is at least as new as the local copy
/// (last-write-wins on `updated_at`) and the local row has no unpushed
/// edits. Local-only columns survive: product photos and the order
/// payment-status cache (recomputed afterwards).
class PullEngine {
  PullEngine({required this.db, required SyncRemote remote})
    : _remote = remote,
      _outbox = OutboxDao(db);

  final AppDatabase db;
  final SyncRemote _remote;
  final OutboxDao _outbox;

  Future<PullReport> pull() async {
    var applied = 0;
    var skipped = 0;
    for (final table in AppDatabase.syncedTables) {
      final r = await _pullTable(table);
      applied += r.applied;
      skipped += r.skipped;
    }
    return (applied: applied, skipped: skipped);
  }

  Future<PullReport> _pullTable(String table) async {
    var applied = 0;
    var skipped = 0;
    var cursor = await _cursor(table);
    while (true) {
      final rows = await _remote.changedSince(
        table,
        since: cursor,
        limit: pullPageSize,
      );
      final touchedOrders = <String>{};
      await db.transaction(() async {
        for (final row in rows) {
          if (await _apply(table, row)) {
            applied++;
            if (table == 'orders') touchedOrders.add(row.str('id'));
            if (table == 'payments' && row['order_id'] is String) {
              touchedOrders.add(row.str('order_id'));
            }
          } else {
            skipped++;
          }
        }
        final updater = PaymentStatusUpdater(db);
        for (final id in touchedOrders) {
          await updater.recompute(id);
        }
        if (rows.isNotEmpty) {
          await _saveCursor(table, rows.last.ts('server_updated_at'));
        }
      });
      if (rows.length < pullPageSize) break;
      final next = rows.last.ts('server_updated_at');
      // A whole page sharing one timestamp can't move an inclusive cursor.
      if (cursor != null && !next.isAfter(cursor)) break;
      cursor = next;
    }
    return (applied: applied, skipped: skipped);
  }

  /// Applies [row] unless local is newer or has unpushed edits.
  Future<bool> _apply(String table, WireRow row) async {
    final id = row.str('id');
    if (await _outbox.hasPending(table, id)) return false;
    final local = await db
        .customSelect(
          'SELECT * FROM "$table" WHERE id = ?',
          variables: [Variable.withString(id)],
        )
        .getSingleOrNull();
    if (local != null) {
      // Same server version already here (the inclusive cursor re-reads
      // boundary rows), or the local copy is newer.
      final seen = local.readNullable<DateTime>('server_updated_at');
      if (seen != null && seen == row.tsOrNull('server_updated_at')) {
        return false;
      }
      if (local.read<DateTime>('updated_at').isAfter(row.ts('updated_at'))) {
        return false;
      }
    }
    final info = db.allTables.firstWhere((t) => t.actualTableName == table);
    await db.into(info).insertOnConflictUpdate(_toRow(table, row, local));
    return true;
  }

  /// The local row for [j], every column written (see [fullRow]).
  Insertable<Object?> _toRow(String table, WireRow j, QueryRow? local) =>
      switch (table) {
        'businesses' => fullRow<BusinessRow>(businessFromWire(j).toRow()),
        'products' => fullRow<ProductRow>(
          productFromWire(
            j,
            localImagePath: local?.readNullable<String>('image_path'),
          ).toRow(),
        ),
        'product_variants' => fullRow<ProductVariantRow>(
          productVariantFromWire(j).toRow(),
        ),
        'customers' => fullRow<CustomerRow>(customerFromWire(j).toRow()),
        'customer_addresses' => fullRow<CustomerAddressRow>(
          customerAddressFromWire(j).toRow(),
        ),
        'orders' => fullRow<OrderRow>(
          orderFromWire(
            j,
            paymentStatus: switch (local?.readNullable<String>(
              'payment_status',
            )) {
              final String s => dbEnumFrom(PaymentStatus.values, s),
              null => PaymentStatus.unpaid,
            },
          ).toRow(),
        ),
        'order_items' => fullRow<OrderItemRow>(orderItemFromWire(j).toRow()),
        'payments' => fullRow<PaymentRow>(
          switch (paymentFromWire(j)) {
            final p when p.proofPath == null => p.copyWith(
              proofPath: switch (local?.readNullable<String>('proof_path')) {
                final String path when isLocalProofPath(path) => path,
                _ => null,
              },
            ),
            final p => p,
          }.toRow(),
        ),
        'message_templates' => fullRow<MessageTemplateRow>(
          messageTemplateFromWire(j).toRow(),
        ),
        'message_log' => fullRow<MessageLogRow>(messageLogFromWire(j).toRow()),
        'expenses' => fullRow<ExpenseRow>(expenseFromWire(j).toRow()),
        'ingredients' => fullRow<IngredientRow>(ingredientFromWire(j).toRow()),
        'recipe_lines' => fullRow<RecipeLineRow>(
          recipeLineFromWire(j).toRow(),
        ),
        _ => throw ArgumentError.value(table, 'table', 'not synced'),
      };

  Future<DateTime?> _cursor(String table) async =>
      (await (db.select(
            db.syncState,
          )..where((s) => s.targetTable.equals(table))).getSingleOrNull())
          ?.lastPulledAt;

  Future<void> _saveCursor(String table, DateTime at) => db
      .into(db.syncState)
      .insertOnConflictUpdate(
        SyncStateCompanion.insert(
          targetTable: table,
          lastPulledAt: Value(at),
        ),
      );
}
