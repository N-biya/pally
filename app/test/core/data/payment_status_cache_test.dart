import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/models/payment.dart';

import '../../helpers/sample_models.dart';

void main() {
  late AppDatabase db;
  late OrderRepository orders;
  late OrderItemRepository items;
  late PaymentRepository payments;
  DateTime clock() => DateTime.utc(2026, 10, 17, 12);

  setUp(() async {
    db = inMemoryDatabase();
    orders = OrderRepository(db, businessId: bizId, clock: clock);
    items = OrderItemRepository(
      db,
      businessId: bizId,
      clock: clock,
      orders: orders,
    );
    payments = PaymentRepository(db, businessId: bizId, clock: clock);
    await orders.upsert(
      minimalOrder().copyWith(id: 'o1', deliveryChargePaisa: 20000),
    );
  });
  tearDown(() => db.close());

  Future<Order> order() async => (await orders.getById('o1'))!;

  OrderItem item(String id, double qty, int price) => OrderItem(
    id: id,
    businessId: bizId,
    orderId: 'o1',
    itemName: 'Cake',
    quantity: qty,
    unitPricePaisa: price,
    lineTotalPaisa: (qty * price).round(),
    createdAt: t0,
    updatedAt: t0,
  );

  Payment payment(
    String id,
    int amount, [
    PaymentKind kind = PaymentKind.partial,
  ]) => Payment(
    id: id,
    businessId: bizId,
    orderId: 'o1',
    amountPaisa: amount,
    method: PaymentMethod.jazzcash,
    kind: kind,
    paidAt: t0,
    createdAt: t0,
    updatedAt: t0,
  );

  test('item changes recompute subtotal and total (and sync them)', () async {
    await items.upsert(item('i1', 1, 300000));
    await items.upsert(item('i2', 2, 50000));
    var o = await order();
    expect(o.subtotalPaisa, 400000);
    expect(o.totalPaisa, 420000);

    await items.softDelete('i2');
    o = await order();
    expect((o.subtotalPaisa, o.totalPaisa), (300000, 320000));

    final pushedOrders = (await orders.outbox.pending()).where(
      (e) => e.targetTable == 'orders',
    );
    expect(pushedOrders.length, greaterThanOrEqualTo(3));
  });

  test('payments move the cached status through every state', () async {
    await items.upsert(item('i1', 1, 300000)); // total 3,200
    expect((await order()).paymentStatus, PaymentStatus.unpaid);

    await payments.upsert(payment('p1', 100000, PaymentKind.advance));
    expect((await order()).paymentStatus, PaymentStatus.partial);

    await payments.upsert(payment('p2', 220000));
    expect((await order()).paymentStatus, PaymentStatus.paid);

    await payments.upsert(payment('p3', 5000));
    expect((await order()).paymentStatus, PaymentStatus.overpaid);

    await payments.upsert(payment('p4', 5000, PaymentKind.refund));
    expect((await order()).paymentStatus, PaymentStatus.paid);

    await payments.softDelete('p2');
    expect((await order()).paymentStatus, PaymentStatus.partial);
  });

  test('order edits (e.g. discount) recompute the status', () async {
    await items.upsert(item('i1', 1, 300000)); // total 3,200
    await payments.upsert(payment('p1', 300000));
    expect((await order()).paymentStatus, PaymentStatus.partial);

    final o = await order();
    await orders.upsert(o.copyWith(discountPaisa: 20000, totalPaisa: 300000));
    expect((await order()).paymentStatus, PaymentStatus.paid);
  });

  test(
    'status cache changes write no outbox entry and keep updated_at',
    () async {
      await items.upsert(item('i1', 1, 300000));
      final before = await order();
      final outboxBefore = (await orders.outbox.pending()).length;

      await payments.upsert(payment('p1', 100000));

      final after = await order();
      expect(after.paymentStatus, PaymentStatus.partial);
      expect(after.updatedAt, before.updatedAt);
      final added = (await orders.outbox.pending()).skip(outboxBefore);
      expect(added.map((e) => e.targetTable), ['payments']);
    },
  );

  test('recompute on a missing order is a no-op', () async {
    await PaymentStatusUpdater(db).recompute('missing');
  });
}
