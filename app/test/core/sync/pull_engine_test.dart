import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/business_mappers.dart';
import 'package:parchi/core/db/mappers/catalog_mappers.dart';
import 'package:parchi/core/db/mappers/customer_mappers.dart';
import 'package:parchi/core/db/mappers/expense_mappers.dart';
import 'package:parchi/core/db/mappers/order_mappers.dart';
import 'package:parchi/core/db/mappers/payment_messaging_mappers.dart';
import 'package:parchi/core/db/mappers/recipe_mappers.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/sync/pull_engine.dart';
import 'package:parchi/core/sync/push_engine.dart';

import '../../helpers/fake_sync_remote.dart';
import '../../helpers/sample_models.dart';

void main() {
  late AppDatabase db;
  late FakeSyncRemote remote;
  late PullEngine pull;

  setUp(() {
    db = inMemoryDatabase();
    remote = FakeSyncRemote();
    pull = PullEngine(db: db, remote: remote);
  });
  tearDown(() => db.close());

  /// Seeds one live row of every synced table, as another phone would.
  void seedAll() {
    remote
      ..seed('businesses', fullBusiness().copyWith(deletedAt: null).toWire())
      ..seed('products', fullProduct().copyWith(deletedAt: null).toWire())
      ..seed(
        'product_variants',
        fullVariant().copyWith(deletedAt: null).toWire(),
      )
      ..seed('customers', fullCustomer().copyWith(deletedAt: null).toWire())
      ..seed(
        'customer_addresses',
        fullAddress().copyWith(deletedAt: null).toWire(),
      )
      ..seed('orders', fullOrder().copyWith(deletedAt: null).toWire())
      ..seed('order_items', fullItem().copyWith(deletedAt: null).toWire())
      ..seed('payments', fullPayment().copyWith(deletedAt: null).toWire())
      ..seed(
        'message_templates',
        fullTemplate().copyWith(deletedAt: null).toWire(),
      )
      ..seed('message_log', fullLog().toWire())
      ..seed('expenses', fullExpense().copyWith(deletedAt: null).toWire())
      ..seed('ingredients', fullIngredient().copyWith(deletedAt: null).toWire())
      ..seed(
        'recipe_lines',
        fullRecipeLine().copyWith(deletedAt: null).toWire(),
      );
  }

  Future<Customer?> customer(String id) async => (await (db.select(
    db.customers,
  )..where((c) => c.id.equals(id))).getSingleOrNull())?.toDomain();

  test('a fresh install restores every table', () async {
    seedAll();
    final r = await pull.pull();
    expect(r, (applied: 13, skipped: 0));
    for (final t in AppDatabase.syncedTables) {
      final n = await db
          .customSelect('SELECT count(*) AS n FROM "$t"')
          .getSingle();
      expect(n.read<int>('n'), 1, reason: t);
    }
    final order = await db.select(db.orders).getSingle();
    expect(order.total, fullOrder().totalPaisa);
    // Recomputed from the pulled payment, not taken from the wire.
    expect(order.paymentStatus, PaymentStatus.partial);
    expect((await customer('c1'))!.name, fullCustomer().name);
  });

  test('pushed from one phone, pulled on another', () async {
    final a = inMemoryDatabase();
    addTearDown(a.close);
    await CustomerRepository(
      a,
      businessId: bizId,
    ).upsert(fullCustomer().copyWith(deletedAt: null));
    await PushEngine(db: a, remote: remote).push();
    await pull.pull();
    expect((await customer('c1'))!.phone, fullCustomer().phone);
  });

  test('cursor: the next pull only brings new changes', () async {
    seedAll();
    await pull.pull();
    expect(await pull.pull(), (applied: 0, skipped: 13));
    remote.seed(
      'customers',
      fullCustomer().copyWith(id: 'c2', phone: null, deletedAt: null).toWire(),
    );
    // The inclusive cursor re-reads the boundary row; that's harmless.
    final r = await pull.pull();
    expect(r.applied, greaterThanOrEqualTo(1));
    expect(await customer('c2'), isNotNull);
    final cursor = await (db.select(
      db.syncState,
    )..where((s) => s.targetTable.equals('customers'))).getSingle();
    expect(cursor.lastPulledAt, isNotNull);
  });

  test('pages of 500 until the table is caught up', () async {
    for (var i = 0; i < 1200; i++) {
      remote.seed(
        'customers',
        fullCustomer()
            .copyWith(id: 'c$i', phone: null, deletedAt: null)
            .toWire(),
      );
    }
    await pull.pull();
    expect(await db.select(db.customers).get(), hasLength(1200));
  });

  group('conflicts (last write wins on updated_at)', () {
    final base = fullCustomer().copyWith(deletedAt: null);

    test('remote newer: remote wins', () async {
      await db.into(db.customers).insert(base.toRow());
      remote.seed(
        'customers',
        base.copyWith(name: 'Remote', updatedAt: t1.add(minute)).toWire(),
      );
      await pull.pull();
      expect((await customer('c1'))!.name, 'Remote');
    });

    test('local newer: local stays', () async {
      await db
          .into(db.customers)
          .insert(
            base.copyWith(name: 'Local', updatedAt: t1.add(minute)).toRow(),
          );
      remote.seed('customers', base.copyWith(name: 'Remote').toWire());
      await pull.pull();
      expect((await customer('c1'))!.name, 'Local');
    });

    test('remote delete newer than a synced local edit: deleted', () async {
      await db.into(db.customers).insert(base.toRow());
      remote.seed(
        'customers',
        base
            .copyWith(updatedAt: t1.add(minute), deletedAt: t1.add(minute))
            .toWire(),
      );
      await pull.pull();
      expect((await customer('c1'))!.deletedAt, isNotNull);
    });

    test('unpushed local edit is never overwritten, even by newer', () async {
      final repo = CustomerRepository(
        db,
        businessId: bizId,
        clock: () => t1,
      );
      await repo.upsert(base.copyWith(name: 'Unpushed'));
      remote.seed(
        'customers',
        base
            .copyWith(updatedAt: t1.add(const Duration(days: 1)))
            .copyWith(deletedAt: t1.add(const Duration(days: 1)))
            .toWire(),
      );
      final r = await pull.pull();
      expect(r.skipped, 1);
      final c = (await customer('c1'))!;
      expect(c.name, 'Unpushed');
      expect(c.deletedAt, isNull);
    });
  });

  test('local-only columns survive a pull', () async {
    await db
        .into(db.products)
        .insert(fullProduct().copyWith(deletedAt: null).toRow());
    remote.seed(
      'products',
      fullProduct()
          .copyWith(name: 'Renamed', updatedAt: t1.add(minute), deletedAt: null)
          .toWire(),
    );
    await pull.pull();
    final p = await db.select(db.products).getSingle();
    expect(p.name, 'Renamed');
    expect(p.imagePath, fullProduct().imagePath);
  });

  test('a pulled payment updates the order payment status', () async {
    seedAll();
    await pull.pull();
    remote.seed(
      'payments',
      fullPayment()
          .copyWith(
            id: 'pay2',
            amountPaisa: fullOrder().totalPaisa - fullPayment().amountPaisa,
            deletedAt: null,
          )
          .toWire(),
    );
    await pull.pull();
    final order = await db.select(db.orders).getSingle();
    expect(order.paymentStatus, PaymentStatus.paid);
    // The cache is local: no outbox entry for it.
    expect(await db.select(db.outbox).get(), isEmpty);
    expect(
      await PaymentRepository(db, businessId: bizId).getById('pay2'),
      isNotNull,
    );
  });
}

const minute = Duration(minutes: 1);
