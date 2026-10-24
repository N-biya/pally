import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/customer_mappers.dart';
import 'package:parchi/core/db/mappers/expense_mappers.dart';
import 'package:parchi/core/db/mappers/order_mappers.dart';
import 'package:parchi/core/db/mappers/payment_messaging_mappers.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/features/insights/data/insights_queries.dart';
import 'package:parchi/features/insights/domain/insights.dart';

import '../../helpers/sample_models.dart';

// Mon 19 Oct – Sun 25 Oct 2026.
final mon = DateTime.utc(2026, 10, 19);
final DayRange week = (from: mon, to: DateTime.utc(2026, 10, 25));

void main() {
  late AppDatabase db;
  late InsightsQueries q;
  setUp(() {
    db = inMemoryDatabase();
    q = InsightsQueries(db, businessId: bizId);
  });
  tearDown(() => db.close());

  Future<void> customer(String id, String name) => db
      .into(db.customers)
      .insert(
        Customer(
          id: id,
          businessId: bizId,
          name: name,
          createdAt: t0,
          updatedAt: t0,
        ).toRow(),
      );

  Future<void> order(
    String id, {
    String? customerId,
    DateTime? date,
    DateTime? created,
    int total = 0,
    OrderStatus status = OrderStatus.confirmed,
  }) => db
      .into(db.orders)
      .insert(
        minimalOrder()
            .copyWith(
              id: id,
              customerId: customerId,
              deliveryDate: date,
              totalPaisa: total,
              status: status,
              createdAt: created ?? t0,
            )
            .toRow(),
      );

  Future<void> item(
    String id,
    String orderId,
    String name,
    double qty,
    int line, {
    String? variantId,
  }) => db
      .into(db.orderItems)
      .insert(
        OrderItem(
          id: id,
          businessId: bizId,
          orderId: orderId,
          itemName: name,
          variantId: variantId,
          quantity: qty,
          unitPricePaisa: line,
          lineTotalPaisa: line,
          createdAt: t0,
          updatedAt: t0,
        ).toRow(),
      );

  Future<void> seed() async {
    await customer('c1', 'Sana');
    await customer('c2', 'Bilal');
    await customer('c3', 'Hina');
    // In the week.
    await order(
      'o1',
      customerId: 'c1',
      date: mon,
      total: 400000,
      status: OrderStatus.delivered,
    );
    await order(
      'o2',
      customerId: 'c1',
      date: mon.add(const Duration(days: 2)),
      total: 200000,
      status: OrderStatus.delivered,
    );
    await order('o3', customerId: 'c2', date: mon, total: 150000);
    // No delivery date: 20:00 UTC Tue is Wed 01:00 in Karachi.
    await order(
      'o4',
      created: DateTime.utc(2026, 10, 20, 20),
      total: 50000,
      status: OrderStatus.delivered,
    );
    // Excluded: cancelled, deleted, out of range.
    await order(
      'o5',
      customerId: 'c2',
      date: mon,
      total: 900000,
      status: OrderStatus.cancelled,
    );
    await order(
      'o6',
      customerId: 'c3',
      date: mon.subtract(const Duration(days: 1)),
      total: 70000,
    );
    await db
        .into(db.orders)
        .insert(
          minimalOrder()
              .copyWith(
                id: 'o7',
                deliveryDate: mon,
                totalPaisa: 1,
                deletedAt: t0,
              )
              .toRow(),
        );

    await item('i1', 'o1', 'Chocolate cake', 2, 300000, variantId: 'v1');
    await item('i2', 'o1', 'Brownies', 1, 100000);
    await item('i3', 'o2', 'Chocolate cake', 1, 200000, variantId: 'v1');
    await item('i4', 'o3', 'brownies', 3, 150000);
    await item('i5', 'o5', 'Pizza', 9, 900000);
  }

  test('summary: revenue counts delivered only, AOV, order count', () async {
    await seed();
    final i = await q.load(week);
    expect(i.revenuePaisa, 650000);
    expect(i.deliveredCount, 3);
    expect(i.averageOrderPaisa, 216667);
    expect(i.orderCount, 4);
  });

  test('best sellers group by variant or name across orders', () async {
    await seed();
    final best = (await q.load(week)).bestSellers;
    expect(best.map((b) => (b.name, b.quantity, b.revenuePaisa)), [
      ('Brownies', 4.0, 250000),
      ('Chocolate cake', 3.0, 500000),
    ]);
  });

  test('top customers, repeat rate and weekday histogram', () async {
    await seed();
    final i = await q.load(week);
    expect(i.topCustomers.map((c) => (c.name, c.orderCount, c.spentPaisa)), [
      ('Sana', 2, 600000),
      ('Bilal', 1, 150000),
    ]);
    // Sana repeats; Bilal's only other order is cancelled.
    expect(i.repeatRate, 0.5);
    expect(i.ordersByWeekday, [2, 0, 2, 0, 0, 0, 0]);
  });

  test('outstanding is all-time positive khata, ignoring the range', () async {
    await seed();
    await db
        .into(db.payments)
        .insert(
          Payment(
            id: 'p1',
            businessId: bizId,
            orderId: 'o1',
            amountPaisa: 500000,
            method: PaymentMethod.cash,
            kind: PaymentKind.finalPayment,
            paidAt: t0,
            createdAt: t0,
            updatedAt: t0,
          ).toRow(),
        );
    // Sana: 600000 − 500000; Bilal 150000; Hina 70000 (out of range).
    expect((await q.load(week)).outstandingPaisa, 320000);
  });

  test('empty range', () async {
    final i = await q.load(week);
    expect(i.revenuePaisa, 0);
    expect(i.averageOrderPaisa, 0);
    expect(i.repeatRate, isNull);
    expect(i.ordersByWeekday, List.filled(7, 0));
  });

  test('rangeFor week starts Monday, month on the 1st', () {
    final thu = DateTime.utc(2026, 10, 22);
    expect(rangeFor(InsightsPeriod.week, thu), (from: mon, to: thu));
    expect(rangeFor(InsightsPeriod.month, thu), (
      from: DateTime.utc(2026, 10),
      to: thu,
    ));
  });

  group('profit by month (V2-G-03)', () {
    Future<void> spend(
      String id,
      DateTime day,
      int paisa, {
      bool gone = false,
    }) => db
        .into(db.expenses)
        .insert(
          fullExpense()
              .copyWith(
                id: id,
                date: day,
                amountPaisa: paisa,
                deletedAt: gone ? t1 : null,
              )
              .toRow(),
        );

    test('revenue of delivered orders minus expenses, six months', () async {
      final today = DateTime.utc(2026, 10, 24);
      await order(
        'a',
        date: DateTime.utc(2026, 10, 3),
        total: 500000,
        status: OrderStatus.delivered,
      );
      await order('b', date: DateTime.utc(2026, 10, 4), total: 900000);
      await order(
        'c',
        date: DateTime.utc(2026, 8, 31),
        total: 100000,
        status: OrderStatus.delivered,
      );
      // Before the six-month window.
      await order(
        'd',
        date: DateTime.utc(2026, 4, 30),
        total: 700000,
        status: OrderStatus.delivered,
      );
      await spend('e1', DateTime.utc(2026, 10), 120000);
      await spend('e2', DateTime.utc(2026, 9, 15), 30000);
      await spend('e3', DateTime.utc(2026, 10, 2), 99900, gone: true);

      final months = await q.loadProfit(today);
      expect(months.map((m) => m.month), [
        for (var m = 5; m <= 10; m++) DateTime.utc(2026, m),
      ]);
      expect(months.last.revenuePaisa, 500000);
      expect(months.last.expensesPaisa, 120000);
      expect(months.last.profitPaisa, 380000);
      expect(months[4].profitPaisa, -30000, reason: 'September: a loss');
      expect(months[3].revenuePaisa, 100000);
      expect(months.first.revenuePaisa, 0);
    });

    test('months roll over the new year', () {
      final months = profitMonths(
        DateTime.utc(2027, 2),
        revenue: const {'2026-12': 5},
        expenses: const {},
      );
      expect(months.first.month, DateTime.utc(2026, 9));
      expect(months[3].revenuePaisa, 5);
    });
  });
}
