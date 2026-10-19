import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/features/orders/data/order_service.dart';
import 'package:parchi/features/orders/domain/order_status_flow.dart';

import '../../helpers/sample_models.dart';

void main() {
  late AppDatabase db;
  late OrderService service;
  final now = DateTime.utc(2026, 10, 19, 9);

  setUp(() {
    db = inMemoryDatabase();
    service = OrderService(db: db, businessId: bizId, clock: () => now);
  });
  tearDown(() => db.close());

  ItemDraft line(String name, double qty, int price, {String? id}) => (
    id: id,
    productId: null,
    variantId: null,
    itemName: name,
    variantName: null,
    quantity: qty,
    unitPricePaisa: price,
    customNote: null,
  );

  Order draft(String id) => minimalOrder().copyWith(
    id: id,
    orderNumber: 0,
    deliveryChargePaisa: 15000,
    discountPaisa: 5000,
  );

  group('save', () {
    test('creates order, lines and totals in one go', () async {
      final o = await service.save(draft('a'), [
        line(' Cake ', 2, 120000),
        line('Brownie', 0.5, 80000),
      ]);
      expect(o.orderNumber, 1001);
      expect(o.subtotalPaisa, 280000);
      expect(o.totalPaisa, 280000 + 15000 - 5000);
      final lines = await service.items.forOrder('a');
      expect(lines.map((l) => l.itemName), ['Cake', 'Brownie']);
      expect(lines.map((l) => l.sortOrder), [0, 1]);
      final outbox = await db.select(db.outbox).get();
      expect(outbox.where((e) => e.targetTable == 'order_items'), hasLength(2));
    });

    test('numbers are local max + 1', () async {
      await service.save(draft('a'), [line('Cake', 1, 100)]);
      final b = await service.save(draft('b'), [line('Cake', 1, 100)]);
      expect(b.orderNumber, 1002);
    });

    test('editing keeps the number and drops removed lines', () async {
      await service.save(draft('a'), [
        line('Cake', 1, 1000, id: 'l1'),
        line('Tea', 1, 500, id: 'l2'),
      ]);
      final edited = await service.save(
        (await service.orders.getById('a'))!.copyWith(notes: 'x'),
        [line('Cake', 3, 1000, id: 'l1')],
      );
      expect(edited.orderNumber, 1001);
      expect(edited.subtotalPaisa, 3000);
      final lines = await service.items.forOrder('a');
      expect(lines.single.id, 'l1');
    });

    test(
      'name snapshots survive catalog changes (stored on the line)',
      () async {
        await service.save(draft('a'), [
          (
            id: null,
            productId: null,
            variantId: null,
            itemName: 'Chocolate cake',
            variantName: '1 kg',
            quantity: 1,
            unitPricePaisa: 100,
            customNote: 'no nuts',
          ),
        ]);
        final l = (await service.items.forOrder('a')).single;
        expect(l.variantName, '1 kg');
        expect(l.customNote, 'no nuts');
      },
    );
  });

  group('transitions', () {
    setUp(() => service.save(draft('a'), [line('Cake', 1, 100)]));

    test('forward any steps; confirmed_at and delivered_at set', () async {
      var o = await service.transition('a', OrderStatus.ready);
      expect(o.confirmedAt, now);
      o = await service.transition('a', OrderStatus.delivered);
      expect(o.deliveredAt, now);
    });

    test('back one step only; leaving delivered clears delivered_at', () async {
      await service.transition('a', OrderStatus.delivered);
      final o = await service.transition('a', OrderStatus.outForDelivery);
      expect(o.deliveredAt, isNull);
      expect(
        () => service.transition('a', OrderStatus.confirmed),
        throwsA(
          isA<TransitionException>().having(
            (e) => e.error,
            'error',
            TransitionError.tooFarBack,
          ),
        ),
      );
    });

    test('undo restores the status even across a pickup skip', () async {
      final before = (await service.transition(
        'a',
        OrderStatus.ready,
      )).copyWith();
      await service.transition('a', OrderStatus.delivered);
      final o = await service.undoTransition(before);
      expect(o.status, OrderStatus.ready);
      expect(o.deliveredAt, isNull);
    });

    test('back to new clears confirmed_at', () async {
      await service.transition('a', OrderStatus.confirmed);
      final o = await service.transition('a', OrderStatus.newOrder);
      expect(o.confirmedAt, isNull);
    });

    test('cancel needs a reason and closes the order', () async {
      expect(
        () => service.transition('a', OrderStatus.cancelled, reason: ' '),
        throwsA(isA<TransitionException>()),
      );
      final o = await service.transition(
        'a',
        OrderStatus.cancelled,
        reason: ' Customer changed mind ',
      );
      expect(o.cancelledReason, 'Customer changed mind');
      expect(
        () => service.transition('a', OrderStatus.confirmed),
        throwsA(isA<TransitionException>()),
      );
    });
  });

  test('nextFor skips out-for-delivery on pickup', () {
    final o = minimalOrder().copyWith(
      status: OrderStatus.ready,
      deliveryType: DeliveryType.pickup,
    );
    expect(OrderStatusFlow.nextFor(o), OrderStatus.delivered);
    expect(
      OrderStatusFlow.nextFor(o.copyWith(deliveryType: DeliveryType.delivery)),
      OrderStatus.outForDelivery,
    );
    expect(OrderStatusFlow.next(OrderStatus.delivered), isNull);
  });

  test('duplicate copies the order to a new date as New', () async {
    final o = await service.save(
      draft('a').copyWith(
        customerId: 'c1',
        deliveryType: DeliveryType.pickup,
        addressText: 'House 12',
        windowStart: 600,
        notes: 'old note',
        rawMessage: 'raw',
      ),
      [line('Cake', 2, 1000)],
    );
    await service.transition('a', OrderStatus.delivered);
    final day = DateTime.utc(2026, 11, 2);
    final copy = await service.duplicate(o.id, day);
    expect(copy.id, isNot(o.id));
    expect(copy.orderNumber, o.orderNumber + 1);
    expect(copy.status, OrderStatus.newOrder);
    expect(copy.deliveryDate, day);
    expect(copy.customerId, 'c1');
    expect(copy.deliveryType, DeliveryType.pickup);
    expect(copy.addressText, 'House 12');
    expect(copy.windowStart, 600);
    expect(copy.notes, isNull);
    expect(copy.rawMessage, isNull);
    expect(copy.deliveredAt, isNull);
    expect(copy.totalPaisa, o.totalPaisa);
    final lines = await service.items.forOrder(copy.id);
    expect(lines.single.itemName, 'Cake');
    expect(lines.single.quantity, 2);
  });

  test('delete soft-deletes order and lines', () async {
    await service.save(draft('a'), [line('Cake', 1, 100)]);
    await service.delete('a');
    expect(await service.orders.getById('a'), isNull);
    expect(await service.items.forOrder('a'), isEmpty);
  });
}
