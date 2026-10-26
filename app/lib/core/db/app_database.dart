import 'package:drift/drift.dart';
import 'package:parchi/core/db/converters.dart';
import 'package:parchi/core/db/tables/local_tables.dart';
import 'package:parchi/core/db/tables/synced_tables.dart';
import 'package:parchi/core/models/enums.dart';
// Used by the generated code (Payments.transactionRefNorm).
import 'package:parchi/core/models/transaction_ref.dart';

part 'app_database.g.dart';

/// The local, encrypted source of truth (ARCH §4.2). Open it with
/// `openEncryptedDatabase`; tests pass an in-memory executor.
///
/// Migrations: bump [schemaVersion], add a step to [_steps] for the old
/// version, and dump the new schema (`dart run drift_dev schema dump
/// lib/core/db/app_database.dart drift_schemas/`). Never edit a released
/// step.
@DriftDatabase(
  tables: [
    Businesses,
    Products,
    ProductVariants,
    Customers,
    CustomerAddresses,
    Orders,
    OrderItems,
    Payments,
    MessageTemplates,
    MessageLog,
    Outbox,
    SyncState,
    CaptureDrafts,
    PrepChecks,
    Expenses,
    Ingredients,
    RecipeLines,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 8;

  /// Synced tables in pull/dependency order (ARCH §5).
  static const syncedTables = [
    'businesses',
    'products',
    'product_variants',
    'customers',
    'customer_addresses',
    'orders',
    'order_items',
    'payments',
    'message_templates',
    'message_log',
    'expenses',
    'ingredients',
    'recipe_lines',
  ];

  /// Upgrade steps keyed by the version being upgraded *from*.
  static final Map<int, Future<void> Function(Migrator m, AppDatabase db)>
  _steps = {
    // v2 (CAP-05): where a capture draft came from.
    1: (m, db) => m.addColumn(db.captureDrafts, db.captureDrafts.source),
    // v3 (SYNC-01): server-rejected outbox entries.
    2: (m, db) => m.addColumn(db.outbox, db.outbox.failed),
    // v4 (PSEC-01): normalised transaction ID (its lookup index is made in
    // beforeOpen).
    3: (m, db) => m.addColumn(db.payments, db.payments.transactionRefNorm),
    // v5 (V2-G-02): expense log.
    4: (m, db) async {
      await m.createTable(db.expenses);
      await m.createIndex(db.expensesBusinessDateIdx);
    },
    // v6 (V2-C-01): ingredients and recipes.
    5: (m, db) async {
      await m.createTable(db.ingredients);
      await m.createTable(db.recipeLines);
      await m.createIndex(db.recipeLinesProductIdx);
    },
    // v7 (WEB-01): order page settings and product visibility.
    6: (m, db) async {
      await m.addColumn(db.businesses, db.businesses.publicSlug);
      await m.addColumn(db.businesses, db.businesses.pageEnabled);
      await m.addColumn(db.businesses, db.businesses.pagePausedUntil);
      await m.addColumn(db.businesses, db.businesses.pageSettings);
      await m.addColumn(db.products, db.products.isPublic);
    },
    // v8: uploaded product picture for the order page.
    7: (m, db) => m.addColumn(db.products, db.products.publicImagePath),
  };

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createPartialIndexes();
    },
    onUpgrade: (m, from, to) async {
      for (var v = from; v < to; v++) {
        final step = _steps[v];
        if (step == null) {
          throw StateError('No migration from schema v$v to v${v + 1}');
        }
        await step(m, this);
      }
    },
    beforeOpen: (_) => ensureTransactionRefIndex(),
  );

  /// Lookup index for PSEC-01's duplicate check. Deliberately **not**
  /// unique: the phone never creates duplicates (every write goes through
  /// `PaymentRepository.upsert`, which refuses them) and the server's unique
  /// index is the authority. A unique local index would break sync when
  /// two phones record the same ID offline — the pull of the other phone's
  /// payment would be refused forever — whereas now the losing payment's
  /// push fails with `23505` and is shown in Settings → Sync.
  Future<void> ensureTransactionRefIndex() => customStatement(
    'CREATE INDEX IF NOT EXISTS payments_txref_norm_idx '
    'ON payments (business_id, transaction_ref_norm) '
    'WHERE transaction_ref_norm IS NOT NULL AND deleted_at IS NULL',
  );

  /// Indexes Drift annotations can't express (partial, mirrors Postgres).
  Future<void> _createPartialIndexes() => customStatement(
    'CREATE UNIQUE INDEX IF NOT EXISTS customers_business_phone_uq '
    'ON customers (business_id, phone) '
    'WHERE phone IS NOT NULL AND deleted_at IS NULL',
  );
}
