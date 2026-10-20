import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/payment.dart';

import '../../helpers/sample_models.dart';

void main() {
  late AppDatabase db;
  late OrderRepository orders;
  late PaymentRepository payments;
  DateTime clock() => DateTime.utc(2026, 10, 20, 12);

  setUp(() async {
    db = inMemoryDatabase();
    orders = OrderRepository(db, businessId: bizId, clock: clock);
    payments = PaymentRepository(db, businessId: bizId, clock: clock);
    for (final id in ['o1', 'o2']) {
      await orders.upsert(
        minimalOrder().copyWith(
          id: id,
          customerId: 'c1',
          totalPaisa: 100000,
          subtotalPaisa: 100000,
        ),
      );
    }
  });
  tearDown(() => db.close());

  Payment pay(
    String id,
    int amount, {
    String order = 'o1',
    String? ref,
    DateTime? at,
  }) => Payment(
    id: id,
    businessId: bizId,
    orderId: order,
    customerId: 'c1',
    amountPaisa: amount,
    method: PaymentMethod.jazzcash,
    kind: PaymentKind.partial,
    transactionRef: ref,
    paidAt: at ?? t0,
    createdAt: t0,
    updatedAt: t0,
  );

  Future<PaymentStatus> status(String id) async =>
      (await orders.getById(id))!.paymentStatus;

  test('record, edit and delete keep the order status right', () async {
    await payments.upsert(pay('p1', 40000));
    expect(await status('o1'), PaymentStatus.partial);
    await payments.upsert(pay('p1', 100000));
    expect(await status('o1'), PaymentStatus.paid);
    await payments.softDelete('p1');
    expect(await status('o1'), PaymentStatus.unpaid);
    expect(await payments.getById('p1'), isNull);
  });

  test('moving a payment to another order updates both', () async {
    await payments.upsert(pay('p1', 100000));
    await payments.upsert(pay('p1', 100000, order: 'o2'));
    expect(await status('o1'), PaymentStatus.unpaid);
    expect(await status('o2'), PaymentStatus.paid);
  });

  test('duplicate transaction reference lookup (PAY-3)', () async {
    await payments.upsert(pay('p1', 1000, ref: 'TX-123ab'));
    expect((await payments.findByTransactionRef('  tx-123AB '))?.id, 'p1');
    expect(
      await payments.findByTransactionRef('TX-123ab', excludeId: 'p1'),
      isNull,
    );
    expect(await payments.findByTransactionRef('TX-999'), isNull);
    expect(await payments.findByTransactionRef('   '), isNull);
    await payments.softDelete('p1');
    expect(await payments.findByTransactionRef('TX-123ab'), isNull);
  });

  test('per-order and per-customer lists', () async {
    await payments.upsert(pay('p1', 1000, at: t0));
    await payments.upsert(pay('p2', 2000, order: 'o2', at: t1));
    await payments.upsert(pay('p3', 3000, at: t1));
    expect(
      (await payments.watchForOrder('o1').first).map((p) => p.id),
      ['p1', 'p3'],
    );
    expect(
      (await payments.watchForCustomer('c1').first).map((p) => p.id).first,
      isIn(['p2', 'p3']), // newest first
    );
    expect(await payments.watchForCustomer('c1').first, hasLength(3));
  });
}
