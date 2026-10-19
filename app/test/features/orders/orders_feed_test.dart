import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';

import '../../helpers/sample_models.dart';

Order order(
  String id,
  int number, {
  DateTime? day,
  OrderStatus status = OrderStatus.newOrder,
  DeliveryType type = DeliveryType.delivery,
  int total = 100000,
  String? customerId,
  int? window,
}) => minimalOrder().copyWith(
  id: id,
  orderNumber: number,
  deliveryDate: day,
  status: status,
  deliveryType: type,
  totalPaisa: total,
  customerId: customerId,
  windowStart: window,
);

OrderItem item(String orderId, String name, {int sort = 0}) => OrderItem(
  id: '$orderId-$name',
  businessId: bizId,
  orderId: orderId,
  itemName: name,
  quantity: 1,
  unitPricePaisa: 100,
  lineTotalPaisa: 100,
  sortOrder: sort,
  createdAt: t0,
  updatedAt: t0,
);

Payment pay(String orderId, int amount) => Payment(
  id: 'p-$orderId-$amount',
  businessId: bizId,
  orderId: orderId,
  amountPaisa: amount,
  method: PaymentMethod.cash,
  kind: PaymentKind.advance,
  paidAt: t0,
  createdAt: t0,
  updatedAt: t0,
);

final ayesha = Customer(
  id: 'c1',
  businessId: bizId,
  name: 'Ayesha Khan',
  createdAt: t0,
  updatedAt: t0,
);

void main() {
  final d19 = DateTime.utc(2026, 10, 19);
  final d20 = DateTime.utc(2026, 10, 20);

  test('joinOrders attaches sorted lines, net paid and customer', () {
    final e = joinOrders(
      [order('a', 1001, customerId: 'c1'), order('b', 1002)],
      [item('a', 'Tea', sort: 1), item('a', 'Cake')],
      [pay('a', 30000)],
      [ayesha],
    );
    expect(e[0].view.items.map((i) => i.itemName), ['Cake', 'Tea']);
    expect(e[0].view.paidPaisa, 30000);
    expect(e[0].customerName, 'Ayesha Khan');
    expect(e[1].view.items, isEmpty);
    expect(e[1].customer, isNull);
  });

  group('filter', () {
    final entries = joinOrders(
      [
        order('a', 1001, customerId: 'c1'),
        order('b', 1024, type: DeliveryType.pickup),
        order('c', 1003, status: OrderStatus.ready),
        order('d', 1004, status: OrderStatus.cancelled),
      ],
      [item('a', 'Chocolate cake'), item('b', 'Biryani')],
      [pay('c', 100000)],
      [ayesha],
    );
    List<String> ids(OrdersFilter f) => [
      for (final e in entries)
        if (f.matches(e)) e.order.id,
    ];

    test('status, delivery type and unpaid', () {
      expect(ids(const OrdersFilter(statuses: {OrderStatus.ready})), ['c']);
      expect(ids(const OrdersFilter(type: DeliveryType.pickup)), ['b']);
      // Paid in full and cancelled orders aren't "unpaid".
      expect(ids(const OrdersFilter(unpaidOnly: true)), ['a', 'b']);
    });

    test('search by #number, customer (fuzzy) and item', () {
      expect(ids(const OrdersFilter(query: '#1024')), ['b']);
      expect(ids(const OrdersFilter(query: 'aysha')), ['a']);
      expect(ids(const OrdersFilter(query: 'biryani')), ['b']);
      expect(ids(const OrdersFilter(query: 'zzz')), isEmpty);
    });
  });

  group('groupByDay', () {
    final entries = joinOrders(
      [
        order('late', 1, day: d20, window: 900),
        order('early', 2, day: d20, window: 540),
        order('first', 3, day: d19, total: 50000),
        order('undated', 4),
        order('done', 5, day: d19, status: OrderStatus.delivered),
        order('off', 6, day: d19, status: OrderStatus.cancelled),
      ],
      const [],
      const [],
      const [],
    );

    test('upcoming: open only, soonest first, by window, undated last', () {
      final g = groupByDay(entries, upcoming: true);
      expect(g.map((x) => x.day), [d19, d20, null]);
      expect(g[1].entries.map((e) => e.order.id), ['early', 'late']);
      expect(g[0].entries.map((e) => e.order.id), ['first']);
    });

    test('all: latest day first; sums skip cancelled', () {
      final g = groupByDay(entries, upcoming: false);
      expect(g.map((x) => x.day), [d20, d19, null]);
      expect(g[1].entries, hasLength(3));
      expect(g[1].totalPaisa, 150000);
    });

    test('2,000 orders filter and group quickly', () {
      final many = joinOrders(
        [
          for (var i = 0; i < 2000; i++)
            order(
              'o$i',
              1000 + i,
              day: d19.add(Duration(days: i % 60)),
              customerId: 'c1',
            ),
        ],
        [for (var i = 0; i < 2000; i++) item('o$i', 'Cake')],
        const [],
        [ayesha],
      );
      final sw = Stopwatch()..start();
      final g = groupByDay(
        [
          for (final e in many)
            if (const OrdersFilter(query: 'cake').matches(e)) e,
        ],
        upcoming: true,
      );
      sw.stop();
      expect(g, hasLength(60));
      expect(sw.elapsedMilliseconds, lessThan(500));
    });
  });
}
