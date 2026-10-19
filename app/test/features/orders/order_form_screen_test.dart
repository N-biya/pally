import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/features/catalog/application/catalog_list.dart';
import 'package:parchi/features/customers/application/customer_detail.dart';
import 'package:parchi/features/orders/application/order_form.dart';
import 'package:parchi/features/orders/application/order_form_saver.dart';
import 'package:parchi/features/orders/application/order_form_seed.dart';
import 'package:parchi/features/orders/data/capacity_checker.dart';
import 'package:parchi/features/orders/data/order_service.dart';
import 'package:parchi/features/orders/presentation/order_form_screen.dart';
import 'package:parchi/features/orders/presentation/widgets/item_picker_sheet.dart';

import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

class _FakeCustomers extends CustomerRepository {
  _FakeCustomers() : super(inMemoryDatabase(), businessId: bizId);
  @override
  Future<List<Customer>> search(String query) async =>
      query.isEmpty ? const [] : [ayesha];
}

class _FakeSaver extends OrderFormSaver {
  _FakeSaver()
    : super(
        service: OrderService(db: inMemoryDatabase(), businessId: bizId),
        customers: _FakeCustomers(),
        addresses: CustomerAddressRepository(
          inMemoryDatabase(),
          businessId: bizId,
        ),
      );

  OrderForm? saved;

  @override
  Future<Order> save(
    OrderForm form, {
    OrderSource source = OrderSource.manual,
    String? rawMessage,
    String? parseJobId,
  }) async {
    saved = form;
    return minimalOrder().copyWith(id: 'o9', orderNumber: 1007);
  }
}

class _FakeCapacity extends CapacityChecker {
  _FakeCapacity(this.warnings) : super(inMemoryDatabase(), businessId: bizId);

  final List<CapacityWarning> warnings;

  @override
  Future<List<CapacityWarning>> check(
    DateTime? day,
    List<CapacityLine> lines, {
    String? excludeOrderId,
  }) async => warnings;
}

final ayesha = Customer(
  id: 'c1',
  businessId: bizId,
  name: 'Ayesha Khan',
  phone: '+923001234567',
  createdAt: t0,
  updatedAt: t0,
);

final CatalogEntry cake = (
  product: Product(
    id: 'p1',
    businessId: bizId,
    name: 'Chocolate cake',
    basePricePaisa: 300000,
    createdAt: t0,
    updatedAt: t0,
  ),
  variants: [
    ProductVariant(
      id: 'v1',
      businessId: bizId,
      productId: 'p1',
      name: '2 lb',
      pricePaisa: 450000,
      createdAt: t0,
      updatedAt: t0,
    ),
  ],
  minPaisa: 450000,
  maxPaisa: 450000,
);

const OrderFormKey newKey = (orderId: null, customerId: null);

void main() {
  late _FakeSaver saver;

  Future<void> pump(
    WidgetTester tester, {
    OrderFormKey key = newKey,
    OrderFormSeed? seed,
    Locale locale = const Locale('en'),
    List<CapacityWarning> capacity = const [],
    bool pushed = false,
  }) async {
    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    saver = _FakeSaver();
    final overrides = <Override>[
      orderFormSeedProvider(key).overrideWith(
        (ref) async =>
            seed ??
            (
              order: null,
              items: const <OrderItem>[],
              customer: null,
              business: fullBusiness().copyWith(deletedAt: null),
              missing: false,
            ),
      ),
      orderableCatalogProvider.overrideWithValue([cake]),
      orderFormSaverProvider.overrideWithValue(saver),
      capacityCheckerProvider.overrideWithValue(_FakeCapacity(capacity)),
      customerRepositoryProvider.overrideWithValue(_FakeCustomers()),
      customerAddressesProvider('c1').overrideWith(
        (ref) => Stream.value([
          CustomerAddress(
            id: 'a1',
            businessId: bizId,
            customerId: 'c1',
            addressText: 'House 12, DHA',
            isDefault: true,
            createdAt: t0,
            updatedAt: t0,
          ),
        ]),
      ),
    ];
    await pumpRouted(
      tester,
      OrderFormScreen(orderId: key.orderId, customerId: key.customerId),
      stubs: ['/orders/:id'],
      overrides: overrides,
      locale: locale,
      pushed: pushed,
    );
  }

  testWidgets('saving an empty form says what is missing', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Save order'));
    await tester.pumpAndSettle();
    expect(find.text('Add a customer'), findsOneWidget);
    expect(find.text('Add at least one item'), findsOneWidget);
    expect(find.text('Pick a delivery date'), findsOneWidget);
    expect(saver.saved, isNull);
  });

  testWidgets('pick customer, add item, pick date, save', (tester) async {
    await pump(tester);
    // Default delivery charge (Rs 250) is the only amount so far.
    expect(find.text('Rs 250'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'ayes');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ayesha Khan'));
    await tester.pumpAndSettle();
    expect(find.text('Change'), findsOneWidget);
    expect(find.text('House 12, DHA'), findsWidgets); // default address

    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chocolate cake'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Add to order'));
    await tester.pumpAndSettle();
    expect(find.text('Chocolate cake (2 lb)'), findsOneWidget);
    // 4,500 + 250 delivery.
    expect(find.text('Rs 4,750'), findsOneWidget);

    await tester.tap(find.text('Pick a date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save order'));
    await tester.pumpAndSettle();
    final f = saver.saved!;
    expect(f.customer?.id, 'c1');
    expect(f.lines.single.variantId, 'v1');
    expect(f.address, 'House 12, DHA');
    expect(f.date, isNotNull);
    expect(find.text('stub:/orders/o9'), findsOneWidget);
  });

  testWidgets('over capacity warns once, then saves anyway', (tester) async {
    const OrderFormKey key = (orderId: 'o2', customerId: null);
    await pump(
      tester,
      key: key,
      pushed: true,
      capacity: [
        (productId: 'p1', name: 'Chocolate cake', total: 11, capacity: 10),
      ],
      seed: (
        order: minimalOrder().copyWith(
          deliveryDate: DateTime.utc(2026, 10, 24),
        ),
        items: [
          OrderItem(
            id: 'i1',
            businessId: bizId,
            orderId: 'o2',
            productId: 'p1',
            itemName: 'Chocolate cake',
            quantity: 3,
            unitPricePaisa: 100,
            lineTotalPaisa: 300,
            createdAt: t0,
            updatedAt: t0,
          ),
        ],
        customer: ayesha,
        business: null,
        missing: false,
      ),
    );
    await tester.tap(find.text('Save order'));
    await tester.pumpAndSettle();
    expect(saver.saved, isNull);
    expect(
      find.textContaining('booked for Sat 24 Oct, over your limit of'),
      findsOneWidget,
    );
    await tester.tap(find.text('Save anyway'));
    await tester.pumpAndSettle();
    expect(saver.saved, isNotNull);
    expect(find.text('stub:home'), findsOneWidget); // edit pops back
  });

  testWidgets('custom item with its own price', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Red velvet slice');
    await tester.pumpAndSettle();
    expect(find.text('Nothing matches. Add it as a custom item?'), findsOne);
    await tester.tap(find.text('Custom item'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(ItemPickerSheet),
            matching: find.byType(TextField),
          )
          .at(1),
      '650',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Add to order'));
    await tester.pumpAndSettle();
    expect(find.text('Red velvet slice'), findsOneWidget);
    expect(find.text('Rs 650'), findsWidgets);
  });

  testWidgets('pickup hides address and delivery charge', (tester) async {
    await pump(tester);
    expect(find.text('Delivery charge'), findsOneWidget);
    await tester.tap(find.text('Pickup'));
    await tester.pumpAndSettle();
    expect(find.text('Delivery charge'), findsNothing);
    expect(find.text('Address'), findsNothing);
  });

  testWidgets('editing shows the order as it is', (tester) async {
    const OrderFormKey key = (orderId: 'o2', customerId: null);
    final order = minimalOrder().copyWith(
      customerId: 'c1',
      deliveryDate: DateTime.utc(2026, 10, 25),
      discountPaisa: 10000,
    );
    await pump(
      tester,
      key: key,
      seed: (
        order: order,
        items: [
          OrderItem(
            id: 'i1',
            businessId: bizId,
            orderId: 'o2',
            itemName: 'Brownie',
            quantity: 6,
            unitPricePaisa: 20000,
            lineTotalPaisa: 120000,
            createdAt: t0,
            updatedAt: t0,
          ),
        ],
        customer: ayesha,
        business: null,
        missing: false,
      ),
    );
    expect(find.text('Edit order'), findsOneWidget);
    expect(find.text('Brownie'), findsOneWidget);
    expect(find.text('Ayesha Khan'), findsOneWidget);
    // 1,200 − 100 discount; this order has no delivery charge.
    expect(find.text('Rs 1,100'), findsOneWidget);
  });

  testWidgets('a missing order says so', (tester) async {
    const OrderFormKey key = (orderId: 'gone', customerId: null);
    await pump(
      tester,
      key: key,
      seed: (
        order: null,
        items: const <OrderItem>[],
        customer: null,
        business: null,
        missing: true,
      ),
    );
    expect(find.text('This order no longer exists.'), findsOneWidget);
  });

  testWidgets('renders in Urdu (RTL) without layout errors', (tester) async {
    await pump(tester, locale: const Locale('ur'));
    expect(find.text('آرڈر محفوظ کریں'), findsOneWidget);
    await tester.tap(find.text('چیز شامل کریں'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chocolate cake'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
