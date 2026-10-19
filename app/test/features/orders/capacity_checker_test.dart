import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/catalog/data/product_repository.dart';
import 'package:parchi/features/orders/data/capacity_checker.dart';
import 'package:parchi/features/orders/data/order_service.dart';

import '../../helpers/sample_models.dart';

void main() {
  late AppDatabase db;
  late OrderService service;
  late CapacityChecker checker;
  final sat = DateTime.utc(2026, 10, 24);
  final sun = DateTime.utc(2026, 10, 25);

  ItemDraft cakes(double qty, {String productId = 'cake'}) => (
    id: null,
    productId: productId,
    variantId: null,
    itemName: 'Cake',
    variantName: null,
    quantity: qty,
    unitPricePaisa: 100,
    customNote: null,
  );

  Future<void> book(
    String id,
    DateTime day,
    double qty, {
    bool cancel = false,
  }) async {
    await service.save(
      minimalOrder().copyWith(id: id, orderNumber: 0, deliveryDate: day),
      [cakes(qty)],
    );
    if (cancel) {
      await service.transition(id, OrderStatus.cancelled, reason: 'x');
    }
  }

  setUp(() async {
    db = inMemoryDatabase();
    service = OrderService(db: db, businessId: bizId);
    checker = CapacityChecker(db, businessId: bizId);
    final products = ProductRepository(db, businessId: bizId);
    for (final (id, cap) in [('cake', 10.0), ('tea', null)]) {
      await products.upsert(
        Product(
          id: id,
          businessId: bizId,
          name: id == 'cake' ? 'Chocolate cake' : 'Tea',
          dailyCapacity: cap,
          createdAt: t0,
          updatedAt: t0,
        ),
      );
    }
    await book('a', sat, 6);
    await book('b', sat, 2);
    await book('gone', sat, 5, cancel: true);
    await book('other-day', sun, 9);
  });
  tearDown(() => db.close());

  test('sums other non-cancelled orders that day', () async {
    expect(await checker.bookedOn(sat), {'cake': 8});
    expect(await checker.bookedOn(sat, excludeOrderId: 'a'), {'cake': 2});
  });

  test('warns when this order takes a product over capacity', () async {
    final w = await checker.check(sat, [(productId: 'cake', quantity: 3)]);
    expect(w.single.name, 'Chocolate cake');
    expect(w.single.total, 11);
    expect(w.single.capacity, 10);
    expect(
      await checker.check(sat, [(productId: 'cake', quantity: 2)]),
      isEmpty,
    );
  });

  test('editing an order does not count it twice', () async {
    final w = await checker.check(
      sat,
      [(productId: 'cake', quantity: 8)],
      excludeOrderId: 'a',
    );
    expect(w, isEmpty); // 2 others + 8 = 10
  });

  test('no capacity, custom items or no date: no warning', () async {
    expect(
      await checker.check(sat, [(productId: 'tea', quantity: 99)]),
      isEmpty,
    );
    expect(
      await checker.check(sat, [(productId: null, quantity: 99)]),
      isEmpty,
    );
    expect(
      await checker.check(null, [(productId: 'cake', quantity: 99)]),
      isEmpty,
    );
  });
}
