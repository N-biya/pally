import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/customer_mappers.dart';
import 'package:parchi/core/db/mappers/order_mappers.dart';
import 'package:parchi/core/db/mappers/payment_messaging_mappers.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/features/insights/data/insights_queries.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/prep/domain/prep_aggregation.dart';

import '../helpers/sample_models.dart';

/// QA-03 (PRD §8): the database side of the performance pass, with 2,000
/// orders. Budgets are generous for a dev PC (a mid-range phone is a few
/// times slower); they catch accidental N+1 queries or a missing index, not
/// micro-regressions. Timings are printed for docs/performance.md.
void main() {
  late AppDatabase db;
  final day0 = DateTime.utc(2026, 7, 1);

  setUpAll(() async {
    db = inMemoryDatabase();
    await db.batch((b) {
      for (var c = 0; c < 300; c++) {
        b.insert(
          db.customers,
          Customer(
            id: 'c$c',
            businessId: bizId,
            name: 'Customer $c',
            phone: '+92300${(1000000 + c).toString()}',
            createdAt: t0,
            updatedAt: t0,
          ).toRow(),
        );
      }
      for (var o = 0; o < 2000; o++) {
        final day = day0.add(Duration(days: o % 120));
        b
          ..insert(
            db.orders,
            minimalOrder()
                .copyWith(
                  id: 'o$o',
                  orderNumber: 1001 + o,
                  customerId: 'c${o % 300}',
                  deliveryDate: day,
                  windowStart: 600 + (o % 4) * 120,
                  status: OrderStatus.values[o % OrderStatus.values.length],
                  totalPaisa: 250000,
                  createdAt: day.subtract(const Duration(days: 2)),
                )
                .toRow(),
          )
          ..insert(
            db.orderItems,
            OrderItem(
              id: 'i$o-a',
              businessId: bizId,
              orderId: 'o$o',
              itemName: 'Chocolate cake',
              variantName: '2 lb',
              quantity: 1,
              unitPricePaisa: 200000,
              lineTotalPaisa: 200000,
              createdAt: t0,
              updatedAt: t0,
            ).toRow(),
          )
          ..insert(
            db.orderItems,
            OrderItem(
              id: 'i$o-b',
              businessId: bizId,
              orderId: 'o$o',
              itemName: 'Cupcakes',
              quantity: 6,
              unitPricePaisa: 8000,
              lineTotalPaisa: 48000,
              sortOrder: 1,
              createdAt: t0,
              updatedAt: t0,
            ).toRow(),
          );
        if (o.isEven) {
          b.insert(
            db.payments,
            Payment(
              id: 'p$o',
              businessId: bizId,
              orderId: 'o$o',
              customerId: 'c${o % 300}',
              amountPaisa: 100000,
              method: PaymentMethod.jazzcash,
              kind: PaymentKind.advance,
              paidAt: day,
              createdAt: t0,
              updatedAt: t0,
            ).toRow(),
          );
        }
      }
    });
  });
  tearDownAll(() => db.close());

  Future<int> timed(String label, Future<void> Function() run) async {
    final sw = Stopwatch()..start();
    await run();
    sw.stop();
    // ignore: avoid_print — QA-03 records these numbers.
    print('QA-03 $label: ${sw.elapsedMilliseconds} ms');
    return sw.elapsedMilliseconds;
  }

  test('orders feed: load 4 tables and join 2,000 orders', () async {
    late List<OrderEntry> entries;
    final ms = await timed('feed load + join', () async {
      final orders = await OrderRepository(
        db,
        businessId: bizId,
      ).watchAll().first;
      final items = await OrderItemRepository(
        db,
        businessId: bizId,
      ).watchAll().first;
      final pays = await PaymentRepository(
        db,
        businessId: bizId,
      ).watchAll().first;
      final customers = await CustomerRepository(
        db,
        businessId: bizId,
      ).watchAll().first;
      entries = joinOrders(orders, items, pays, customers);
    });
    expect(entries, hasLength(2000));
    expect(ms, lessThan(2000));

    final joinMs = await timed('join only', () async {
      final orders = entries.map((e) => e.order).toList();
      joinOrders(orders, const [], const [], const []);
    });
    expect(joinMs, lessThan(300));
  });

  test('breakdown per table (first emission)', () async {
    await timed(
      '  orders table',
      () => OrderRepository(db, businessId: bizId).watchAll().first,
    );
    await timed(
      '  order_items table',
      () => OrderItemRepository(db, businessId: bizId).watchAll().first,
    );
    await timed(
      '  payments table',
      () => PaymentRepository(db, businessId: bizId).watchAll().first,
    );
    await timed(
      '  customers table',
      () => CustomerRepository(db, businessId: bizId).watchAll().first,
    );
  });

  test('insights for a 90-day range', () async {
    final ms = await timed(
      'insights 90 days',
      () => InsightsQueries(
        db,
        businessId: bizId,
      ).load((from: day0, to: day0.add(const Duration(days: 89)))),
    );
    expect(ms, lessThan(1000));
  });

  test('prep list for one busy day', () async {
    final orders = await OrderRepository(
      db,
      businessId: bizId,
    ).watchAll().first;
    final items = await OrderItemRepository(
      db,
      businessId: bizId,
    ).watchAll().first;
    final entries = joinOrders(orders, items, const [], const []);
    final ms = await timed('prep aggregate (all 2,000)', () async {
      aggregatePrep(
        [for (final e in entries) e.view],
        includeNew: true,
        byWindow: true,
      );
    });
    expect(ms, lessThan(300));
  });
}
