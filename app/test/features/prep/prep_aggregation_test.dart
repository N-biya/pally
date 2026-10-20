import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';
import 'package:parchi/features/prep/domain/prep_aggregation.dart';

import '../../helpers/sample_models.dart';

OrderItem item(
  String id, {
  String? product,
  String? variant,
  String name = 'Chocolate cake',
  String? variantName,
  double qty = 1,
  String? note,
}) => OrderItem(
  id: id,
  businessId: bizId,
  orderId: 'o',
  productId: product,
  variantId: variant,
  itemName: name,
  variantName: variantName,
  quantity: qty,
  unitPricePaisa: 0,
  lineTotalPaisa: 0,
  customNote: note,
  createdAt: t0,
  updatedAt: t0,
);

OrderView order(
  int number,
  List<OrderItem> items, {
  OrderStatus status = OrderStatus.confirmed,
  int? start,
  int? end,
}) => (
  order: minimalOrder().copyWith(
    id: 'o$number',
    orderNumber: number,
    status: status,
    windowStart: start,
    windowEnd: end,
  ),
  items: items,
  paidPaisa: 0,
);

void main() {
  List<PrepGroup> agg(
    List<OrderView> orders, {
    bool includeNew = true,
    bool byWindow = false,
  }) => aggregatePrep(orders, includeNew: includeNew, byWindow: byWindow);

  test('sums by product + variant, notes with order numbers', () {
    final g = agg([
      order(1027, [
        item(
          'a',
          product: 'cake',
          variant: '2lb',
          variantName: '2 lb',
          qty: 3,
          note: 'less sugar',
        ),
      ]),
      order(1024, [
        item(
          'b',
          product: 'cake',
          variant: '2lb',
          variantName: '2 lb',
          qty: 4,
          note: 'Happy Birthday Ali',
        ),
        item('c', product: 'cake', variant: '1lb', variantName: '1 lb', qty: 3),
      ]),
    ]).single;
    expect(g.lines.map((l) => (l.variantName, l.quantity)), [
      ('1 lb', 3.0),
      ('2 lb', 7.0),
    ]);
    expect(g.lines.last.notes, [
      (orderNumber: 1024, note: 'Happy Birthday Ali'),
      (orderNumber: 1027, note: 'less sugar'),
    ]);
  });

  test('cancelled, ready and delivered are excluded', () {
    final g = agg([
      order(1, [item('a', product: 'p', qty: 2)]),
      order(2, [
        item('b', product: 'p', qty: 5),
      ], status: OrderStatus.cancelled),
      order(3, [item('c', product: 'p', qty: 5)], status: OrderStatus.ready),
      order(4, [
        item('d', product: 'p', qty: 5),
      ], status: OrderStatus.delivered),
      order(5, [
        item('e', product: 'p'),
      ], status: OrderStatus.preparing),
    ]);
    expect(g.single.lines.single.quantity, 3);
  });

  test('new orders only when asked, and marked', () {
    final orders = [
      order(1, [item('a', product: 'p', qty: 2)]),
      order(2, [item('b', product: 'p')], status: OrderStatus.newOrder),
    ];
    final withNew = agg(orders).single.lines.single;
    expect(withNew.quantity, 3);
    expect(withNew.fromNew, isTrue);
    final without = agg(orders, includeNew: false).single.lines.single;
    expect(without.quantity, 2);
    expect(without.fromNew, isFalse);
  });

  test('custom items group by normalized name', () {
    final lines = agg([
      order(1, [item('a', name: 'Pista  Kulfi', qty: 2)]),
      order(2, [item('b', name: ' pista kulfi ', qty: 3)]),
      order(3, [item('c', name: 'Rasmalai')]),
    ]).single.lines;
    expect(lines.map((l) => (l.name, l.quantity)), [
      ('Pista  Kulfi', 5.0),
      ('Rasmalai', 1.0),
    ]);
  });

  test('decimals add up (kg)', () {
    final line = agg([
      order(1, [item('a', product: 'biryani', qty: 1.5)]),
      order(2, [item('b', product: 'biryani', qty: 2.25)]),
    ]).single.lines.single;
    expect(line.quantity, 3.75);
  });

  test('grouped by window, earliest first, no time last', () {
    final g = agg([
      order(1, [item('a', product: 'p')]),
      order(
        2,
        [item('b', product: 'p')],
        start: 16 * 60,
        end: 18 * 60,
      ),
      order(
        3,
        [item('c', product: 'p', qty: 2)],
        start: 10 * 60,
        end: 12 * 60,
      ),
      order(
        4,
        [item('d', product: 'p')],
        start: 16 * 60,
        end: 18 * 60,
      ),
    ], byWindow: true);
    expect(g.map((x) => (x.start, x.anyTime, x.lines.single.quantity)), [
      (600, false, 2.0),
      (960, false, 2.0),
      (null, true, 1.0),
    ]);
  });

  test('nothing to make: no groups', () {
    expect(agg([]), isEmpty);
    expect(
      agg([
        order(1, [item('a')], status: OrderStatus.cancelled),
      ]),
      isEmpty,
    );
  });
}
