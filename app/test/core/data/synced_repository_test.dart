import 'dart:convert';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/data/synced_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/customer_mappers.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';

import '../../helpers/sample_models.dart';

void main() {
  late AppDatabase db;
  late CustomerRepository repo;
  var clock = DateTime.utc(2026, 10, 17, 12);

  setUp(() {
    db = inMemoryDatabase();
    clock = DateTime.utc(2026, 10, 17, 12);
    repo = CustomerRepository(db, businessId: bizId, clock: () => clock);
  });
  tearDown(() => db.close());

  Customer customer(String id, {String biz = bizId}) => Customer(
    id: id,
    businessId: biz,
    name: 'Customer $id',
    createdAt: t0,
    updatedAt: t0,
  );

  test(
    'upsert stamps updated_at, writes the row and one outbox entry',
    () async {
      final saved = await repo.upsert(customer('c1'));
      expect(saved.updatedAt, clock);
      expect(await repo.getById('c1'), saved);

      final entries = await repo.outbox.pending();
      expect(entries, hasLength(1));
      final e = entries.single;
      expect(
        (e.targetTable, e.rowId, e.op),
        ('customers', 'c1', OutboxOp.upsert),
      );
      final payload = jsonDecode(e.payloadJson) as Map<String, Object?>;
      expect(payload['updated_at'], '2026-10-17T12:00:00.000Z');
      expect(payload['business_id'], bizId);
    },
  );

  test('second upsert updates in place and appends another entry', () async {
    await repo.upsert(customer('c1'));
    clock = clock.add(const Duration(minutes: 5));
    final c = (await repo.getById('c1'))!;
    await repo.upsert(c.copyWith(name: 'Ayesha'));
    expect((await repo.getAll()).single.name, 'Ayesha');
    expect(await repo.outbox.pending(), hasLength(2));
  });

  test('clearing a field sticks (nulls are written, not skipped)', () async {
    await repo.upsert(customer('c1').copyWith(notes: 'Gate code 12'));
    final c = (await repo.getById('c1'))!;
    await repo.upsert(c.copyWith(notes: null));
    expect((await repo.getById('c1'))!.notes, isNull);
  });

  test('row and outbox are written atomically', () async {
    // Make the outbox insert fail: the row write must roll back too.
    await db.customStatement('''
      CREATE TRIGGER fail_outbox BEFORE INSERT ON outbox
      BEGIN SELECT RAISE(ABORT, 'boom'); END''');
    await expectLater(repo.upsert(customer('c1')), throwsA(anything));
    final rows = await db
        .customSelect('SELECT COUNT(*) AS n FROM customers')
        .getSingle();
    expect(rows.read<int>('n'), 0);
  });

  test('softDelete tombstones, queues a delete, and hides the row', () async {
    await repo.upsert(customer('c1'));
    clock = clock.add(const Duration(hours: 1));
    await repo.softDelete('c1');

    expect(await repo.getById('c1'), isNull);
    expect(await repo.getAll(), isEmpty);
    final raw = await db.select(db.customers).getSingle();
    expect(raw.deletedAt, clock);
    expect(raw.updatedAt, clock);
    final last = (await repo.outbox.pending()).last;
    expect(last.op, OutboxOp.delete);
    expect(
      (jsonDecode(last.payloadJson) as Map<String, Object?>)['deleted_at'],
      isNotNull,
    );
  });

  test('softDelete of a missing row is a no-op', () async {
    await repo.softDelete('nope');
    expect(await repo.outbox.pending(), isEmpty);
  });

  test('reads are scoped to the current business', () async {
    await db.into(db.customers).insert(customer('x', biz: 'other').toRow());
    await repo.upsert(customer('c1'));
    expect((await repo.getAll()).map((c) => c.id), ['c1']);
    expect(await repo.getById('x'), isNull);
  });

  test('writes for another business are refused', () {
    expect(
      () => repo.upsert(customer('x', biz: 'other')),
      throwsA(isA<WrongBusinessException>()),
    );
  });

  test('watchAll emits on every change, newest first', () async {
    final stream = repo.watchAll();
    final emissions = <List<String>>[];
    final sub = stream.listen(
      (l) => emissions.add(l.map((c) => c.id).toList()),
    );
    addTearDown(sub.cancel);

    await pumpEventQueue();
    await repo.upsert(customer('c1'));
    await pumpEventQueue();
    await repo.upsert(customer('c2').copyWith(createdAt: t1));
    await pumpEventQueue();
    await repo.softDelete('c1');
    await pumpEventQueue();

    expect(emissions.first, isEmpty);
    expect(emissions, contains(equals(['c2', 'c1'])));
    expect(emissions.last, ['c2']);
  });

  test('watchById follows the row until it is deleted', () async {
    await repo.upsert(customer('c1'));
    final values = <String?>[];
    final sub = repo.watchById('c1').listen((c) => values.add(c?.name));
    addTearDown(sub.cancel);
    await pumpEventQueue();
    await repo.upsert((await repo.getById('c1'))!.copyWith(name: 'New'));
    await pumpEventQueue();
    await repo.softDelete('c1');
    await pumpEventQueue();
    expect(values, ['Customer c1', 'New', null]);
  });

  test('outbox reports pending edits per row', () async {
    await repo.upsert(customer('c1'));
    expect(await repo.outbox.hasPending('customers', 'c1'), isTrue);
    expect(await repo.outbox.hasPending('customers', 'c2'), isFalse);
    expect(await repo.outbox.watchCount().first, 1);
  });

  test('uses an index-friendly filter (sanity)', () async {
    final plan = await db
        .customSelect(
          'EXPLAIN QUERY PLAN SELECT * FROM orders '
          'WHERE business_id = ? AND delivery_date = ?',
          variables: [const Variable(bizId), const Variable('2026-10-17')],
        )
        .get();
    expect(
      plan.map((r) => r.read<String>('detail')).join(),
      contains('orders_business_date_idx'),
    );
  });
}
