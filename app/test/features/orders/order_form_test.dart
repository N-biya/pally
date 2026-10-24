import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/business.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/orders/application/order_form.dart';
import 'package:parchi/features/orders/application/order_form_saver.dart';
import 'package:parchi/features/orders/data/order_service.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';

import '../../helpers/sample_models.dart';

void main() {
  final day = DateTime.utc(2026, 10, 25);
  const cake = OrderLine(
    productId: 'p1',
    name: 'Cake',
    quantity: 2,
    unitPricePaisa: 150000,
  );

  group('OrderForm', () {
    test('lists what is missing', () {
      final f = OrderForm();
      expect(f.problems, {
        OrderFormProblem.customer,
        OrderFormProblem.items,
        OrderFormProblem.date,
      });
      f
        ..newCustomerName = 'Ayesha'
        ..addLine(cake)
        ..setDate(day);
      expect(f.problems, isEmpty);
      f.discountInvalid = true;
      expect(f.problems, {OrderFormProblem.money});
    });

    test('totals; pickup drops the delivery charge', () {
      final f = OrderForm(defaultDeliveryChargePaisa: 20000)
        ..addLine(cake)
        ..discountPaisa = 10000;
      expect(f.subtotalPaisa, 300000);
      expect(f.totalPaisa, 310000);
      f.setDeliveryType(DeliveryType.pickup);
      expect(f.totalPaisa, 290000);
      // An invalid charge doesn't block a pickup order.
      f.chargeInvalid = true;
      expect(f.problems.contains(OrderFormProblem.money), isFalse);
    });

    test('repeat copies the last order but keeps the date (V2-G-01)', () {
      final last = fullOrder().copyWith(
        deliveryType: DeliveryType.pickup,
        windowStart: 600,
        windowEnd: 720,
        addressText: 'Gate 2',
        deliveryChargePaisa: 0,
      );
      final f = OrderForm(defaultDate: day)
        ..addLine(cake)
        ..repeat(last, [fullItem()]);
      expect(f.lines.single.name, fullItem().itemName);
      expect(f.lines.single.id, isNull, reason: 'a new line, not the old');
      expect(f.lines.single.quantity, fullItem().quantity);
      expect(f.deliveryType, DeliveryType.pickup);
      expect((f.windowStart, f.windowEnd), (600, 720));
      expect(f.address, 'Gate 2');
      expect(f.date, day);
    });

    test('quantity changes keep the line', () {
      final f = OrderForm()
        ..addLine(cake)
        ..setQuantity(0, 3);
      expect(f.lines.single.totalPaisa, 450000);
      expect(f.lines.single.productId, 'p1');
    });
  });

  group('time windows', () {
    test('settings presets, else defaults', () {
      Business b(Map<String, Object?> s) =>
          fullBusiness().copyWith(settings: s);
      expect(timeWindowPresets(null), defaultTimeWindows);
      expect(timeWindowPresets(b({'timeWindows': 'junk'})), defaultTimeWindows);
      expect(
        timeWindowPresets(
          b({
            'timeWindows': [
              {'label': 'Morning', 'start': '10:00', 'end': '11:00'},
              {'start': '9:30', 'end': '12:00'},
              {'start': '13:00', 'end': '12:00'}, // backwards
              {'start': 600, 'end': 660}, // not HH:MM
            ],
          }),
        ),
        [
          (start: 600, end: 660, label: 'Morning'),
          (start: 570, end: 720, label: null),
        ],
      );
      expect(parseHhMm('23:59'), 1439);
      expect(parseHhMm('24:00'), isNull);
    });
  });

  group('OrderFormSaver', () {
    late AppDatabase db;
    late OrderFormSaver saver;
    late CustomerRepository customers;
    late CustomerAddressRepository addresses;

    setUp(() {
      db = inMemoryDatabase();
      customers = CustomerRepository(db, businessId: bizId);
      addresses = CustomerAddressRepository(db, businessId: bizId);
      saver = OrderFormSaver(
        service: OrderService(db: db, businessId: bizId),
        customers: customers,
        addresses: addresses,
      );
    });
    tearDown(() => db.close());

    OrderForm filled() => OrderForm(defaultDeliveryChargePaisa: 20000)
      ..newCustomerName = ' Ayesha '
      ..newCustomerPhone = '0300 1234567'
      ..addLine(cake)
      ..setDate(day)
      ..setWindow(540, 720)
      ..address = 'House 12, DHA'
      ..notes = '  less sugar ';

    test('creates customer, address and order', () async {
      final o = await saver.save(filled());
      final c = (await customers.getById(o.customerId!))!;
      expect(c.name, 'Ayesha');
      expect(c.phone, '+923001234567');
      final a = await addresses.forCustomer(c.id);
      expect(a.single.addressText, 'House 12, DHA');
      expect(a.single.isDefault, isTrue);
      expect(o.orderNumber, 1001);
      expect(o.totalPaisa, 320000);
      expect(o.windowStart, 540);
      expect(o.notes, 'less sugar');
      expect(o.source, OrderSource.manual);
    });

    test('a typed phone that exists reuses that customer', () async {
      final first = await saver.save(filled());
      final second = await saver.save(
        filled()..newCustomerName = 'Ayesha K',
      );
      expect(second.customerId, first.customerId);
      expect(await customers.getAll(), hasLength(1));
      // Same address isn't saved twice.
      expect(await addresses.forCustomer(first.customerId!), hasLength(1));
    });

    test('pickup stores no address or charge', () async {
      final o = await saver.save(
        filled()..setDeliveryType(DeliveryType.pickup),
      );
      expect(o.addressText, isNull);
      expect(o.deliveryChargePaisa, 0);
      expect(await addresses.forCustomer(o.customerId!), isEmpty);
    });

    test('editing keeps number and customer, replaces lines', () async {
      final o = await saver.save(filled());
      final service = saver.service;
      final items = await service.items.forOrder(o.id);
      final c = (await customers.getById(o.customerId!))!;
      final edit = OrderForm(existing: o, items: items, customer: c)
        ..removeLine(0)
        ..addLine(
          const OrderLine(name: 'Tea', quantity: 1, unitPricePaisa: 5000),
        );
      final saved = await saver.save(edit);
      expect(saved.orderNumber, o.orderNumber);
      expect(saved.customerId, c.id);
      expect(
        (await service.items.forOrder(o.id)).map((i) => i.itemName),
        ['Tea'],
      );
    });

    test('a picked customer is used as is', () async {
      final c = await customers.upsert(
        Customer(
          id: 'c1',
          businessId: bizId,
          name: 'Bilal',
          createdAt: t0,
          updatedAt: t0,
        ),
      );
      final o = await saver.save(filled()..pickCustomer(c));
      expect(o.customerId, 'c1');
    });
  });
}
