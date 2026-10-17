import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/customer_mappers.dart';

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

  test('schema version 1', () async {
    expect(db.schemaVersion, 1);
    final v = await db.customSelect('PRAGMA user_version').getSingle();
    expect(v.read<int>('user_version'), 1);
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
        'customers_business_phone_uq',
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

  test('upgrading with no registered step fails loudly', () async {
    final future = _FutureDatabase();
    addTearDown(future.close);
    await expectLater(
      future.customSelect('SELECT 1').get(),
      throwsA(isA<StateError>()),
    );
  });
}

/// A pretend v1 file opened by a v2 app with no v1→v2 step registered.
class _FutureDatabase extends AppDatabase {
  _FutureDatabase()
    : super(
        NativeDatabase.memory(
          setup: (raw) {
            raw.execute('PRAGMA user_version = 1');
          },
        ),
      );

  @override
  int get schemaVersion => 2;
}
