import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/customer_mappers.dart';
import 'package:parchi/core/db/mappers/expense_mappers.dart';
import 'package:parchi/core/db/mappers/recipe_mappers.dart';

import '../../helpers/sample_models.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = inMemoryDatabase());
  tearDown(() => db.close());

  Future<Set<String>> names(String type) async =>
      (await db
              .customSelect(
                "SELECT name FROM sqlite_master WHERE type = '$type'",
              )
              .get())
          .map((r) => r.read<String>('name'))
          .toSet();

  test('schema version 8', () async {
    expect(db.schemaVersion, 8);
    final v = await db.customSelect('PRAGMA user_version').getSingle();
    expect(v.read<int>('user_version'), 8);
  });

  test('v1 → v2 adds capture_drafts.source, keeping old drafts', () async {
    final old = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) => raw
          ..execute(
            'CREATE TABLE capture_drafts (id TEXT NOT NULL PRIMARY KEY, '
            'input_type TEXT NOT NULL, text TEXT, audio_path TEXT, '
            "image_path TEXT, status TEXT NOT NULL DEFAULT 'queued', "
            'parse_result_json TEXT, error TEXT, created_at TEXT NOT NULL)',
          )
          ..execute(
            'CREATE TABLE outbox (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, '
            'table_name TEXT NOT NULL, row_id TEXT NOT NULL, op TEXT NOT NULL, '
            'payload_json TEXT NOT NULL, attempts INTEGER NOT NULL DEFAULT 0, '
            'last_error TEXT, next_attempt_at TEXT, created_at TEXT NOT NULL)',
          )
          ..execute(
            'INSERT INTO capture_drafts (id, input_type, text, created_at) '
            "VALUES ('d1', 'text', 'hi', '2026-10-19T00:00:00.000Z')",
          )
          ..execute(_paymentsV3)
          ..execute(_businessesV6)
          ..execute(_productsV6)
          ..execute('PRAGMA user_version = 1'),
      ),
    );
    addTearDown(old.close);
    final row = await old.select(old.captureDrafts).getSingle();
    expect(row.body, 'hi');
    expect(row.source, isNull);
  });

  test('every synced table plus local tables exist', () async {
    final tables = await names('table');
    expect(tables, containsAll(AppDatabase.syncedTables));
    expect(
      tables,
      containsAll(['outbox', 'sync_state', 'capture_drafts', 'prep_checks']),
    );
  });

  test('ARCH §14 indexes exist', () async {
    expect(
      await names('index'),
      containsAll([
        'orders_business_date_idx',
        'orders_customer_idx',
        'order_items_order_idx',
        'payments_order_idx',
        'payments_txref_idx',
        'payments_txref_norm_idx',
        'customers_business_phone_uq',
        'expenses_business_date_idx',
      ]),
    );
  });

  test('phone is unique per business only among live customers', () async {
    final c = fullCustomer().copyWith(deletedAt: null);
    await db.into(db.customers).insert(c.toRow());
    expect(
      () => db.into(db.customers).insert(c.copyWith(id: 'c2').toRow()),
      throwsA(isA<SqliteException>()),
    );
    // Deleted or phone-less duplicates are fine.
    await db
        .into(db.customers)
        .insert(c.copyWith(id: 'c3', deletedAt: t1).toRow());
    await db
        .into(db.customers)
        .insert(c.copyWith(id: 'c4', phone: null).toRow());
    await db
        .into(db.customers)
        .insert(c.copyWith(id: 'c5', phone: null).toRow());
  });

  test('v2 → v3 adds outbox.failed, keeping pending entries', () async {
    final old = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) => raw
          ..execute(
            'CREATE TABLE outbox (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, '
            'table_name TEXT NOT NULL, row_id TEXT NOT NULL, op TEXT NOT NULL, '
            'payload_json TEXT NOT NULL, attempts INTEGER NOT NULL DEFAULT 0, '
            'last_error TEXT, next_attempt_at TEXT, created_at TEXT NOT NULL)',
          )
          ..execute(
            'INSERT INTO outbox (table_name, row_id, op, payload_json, created_at) '
            "VALUES ('orders', 'o1', 'upsert', '{}', '2026-10-20T00:00:00.000Z')",
          )
          ..execute(_paymentsV3)
          ..execute(_businessesV6)
          ..execute(_productsV6)
          ..execute('PRAGMA user_version = 2'),
      ),
    );
    addTearDown(old.close);
    final row = await old.select(old.outbox).getSingle();
    expect(row.rowId, 'o1');
    expect(row.failed, isFalse);
  });

  test('v4 → v6 creates the expenses, ingredients and recipe tables', () async {
    final dir = await Directory.systemTemp.createTemp('v4');
    final file = File('${dir.path}/app.db');
    final v4 = AppDatabase(NativeDatabase(file));
    await v4.customStatement('DROP TABLE expenses');
    await v4.customStatement('DROP TABLE ingredients');
    await v4.customStatement('DROP TABLE recipe_lines');
    await v4.customStatement('ALTER TABLE businesses DROP COLUMN public_slug');
    await v4.customStatement('ALTER TABLE businesses DROP COLUMN page_enabled');
    await v4.customStatement(
      'ALTER TABLE businesses DROP COLUMN page_paused_until',
    );
    await v4.customStatement(
      'ALTER TABLE businesses DROP COLUMN page_settings',
    );
    await v4.customStatement('ALTER TABLE products DROP COLUMN is_public');
    await v4.customStatement(
      'ALTER TABLE products DROP COLUMN public_image_path',
    );
    await v4.customStatement('PRAGMA user_version = 4');
    await v4.close();
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    await db.into(db.expenses).insert(fullExpense().toRow());
    expect(await db.select(db.expenses).get(), hasLength(1));
    final idx = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE name = 'expenses_business_date_idx'",
        )
        .get();
    expect(idx, hasLength(1));
    await db.into(db.recipeLines).insert(fullRecipeLine().toRow());
  });

  test('upgrading with no registered step fails loudly', () async {
    final future = _FutureDatabase();
    addTearDown(future.close);
    await expectLater(
      future.customSelect('SELECT 1').get(),
      throwsA(isA<StateError>()),
    );
  });
}

/// The payments columns that the v3 → v4 step (PSEC-01) builds on; old
/// partial test schemas include it because every real phone has it.
const _paymentsV3 =
    'CREATE TABLE payments (id TEXT NOT NULL PRIMARY KEY, '
    'business_id TEXT NOT NULL, transaction_ref TEXT, deleted_at TEXT)';

/// The tables the v6 → v7 step (WEB-01) adds columns to, as above.
const _businessesV6 = 'CREATE TABLE businesses (id TEXT NOT NULL PRIMARY KEY)';
const _productsV6 = 'CREATE TABLE products (id TEXT NOT NULL PRIMARY KEY)';

/// A pretend v8 file opened by a v9 app with no v4→v5 step registered.
class _FutureDatabase extends AppDatabase {
  _FutureDatabase()
    : super(
        NativeDatabase.memory(
          setup: (raw) {
            raw.execute('PRAGMA user_version = 8');
          },
        ),
      );

  @override
  int get schemaVersion => 9;
}
