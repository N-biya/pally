import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/features/customers/application/customer_detail.dart';
import 'package:parchi/features/customers/presentation/customer_detail_screen.dart';
import 'package:parchi/features/customers/presentation/customer_edit_screen.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

final sana = Customer(
  id: 'c1',
  businessId: bizId,
  name: 'Sana',
  phone: '+923001234567',
  notes: 'Gate 2',
  createdAt: t0,
  updatedAt: t0,
);

OrderItem item(String name, double qty, {String? variant}) => OrderItem(
  id: name,
  businessId: bizId,
  orderId: 'o1',
  itemName: name,
  variantName: variant,
  quantity: qty,
  unitPricePaisa: 100,
  lineTotalPaisa: 100,
  createdAt: t0,
  updatedAt: t0,
);

OrderView view({
  OrderStatus status = OrderStatus.confirmed,
  int total = 480000,
  int paid = 200000,
}) => (
  order: minimalOrder().copyWith(
    id: 'o1',
    orderNumber: 1024,
    status: status,
    totalPaisa: total,
    // Sat 18 Oct 2026, 16:00–18:00 Karachi.
    deliveryDate: DateTime.utc(2026, 10, 18),
    windowStart: 16 * 60,
    windowEnd: 18 * 60,
  ),
  items: [
    item('Cake', 1, variant: '2 lb'),
    item('Brownies', 0.5),
  ],
  paidPaisa: paid,
);

void main() {
  test('lastOrderOf skips cancelled orders (V2-G-01)', () {
    final cancelled = view(status: OrderStatus.cancelled);
    final done = view(status: OrderStatus.delivered);
    expect(lastOrderOf([cancelled, done]), same(done));
    expect(lastOrderOf([cancelled]), isNull);
  });

  group('slipFromOrder', () {
    test('items, window, due and payment come from the order', () {
      final s = slipFromOrder(
        view(),
        customerName: 'Sana',
        now: DateTime.utc(2026, 10, 18, 10),
      );
      expect(s.items.map((i) => '${i.quantity} ${i.name}'), [
        '1 Cake (2 lb)',
        '0.5 Brownies',
      ]);
      expect(s.dueStart, DateTime.utc(2026, 10, 18, 11));
      expect(s.dueEnd, DateTime.utc(2026, 10, 18, 13));
      expect(s.duePaisa, 280000);
      expect(s.overdue, isFalse);
    });

    test('overdue only after the window and while still open', () {
      final late = DateTime.utc(2026, 10, 18, 14);
      expect(
        slipFromOrder(view(), customerName: 'S', now: late).overdue,
        isTrue,
      );
      expect(
        slipFromOrder(
          view(status: OrderStatus.delivered),
          customerName: 'S',
          now: late,
        ).overdue,
        isFalse,
      );
    });

    test('cancelled and overpaid orders show nothing due', () {
      expect(
        slipFromOrder(
          view(status: OrderStatus.cancelled),
          customerName: 'S',
        ).duePaisa,
        0,
      );
      expect(slipFromOrder(view(paid: 500000), customerName: 'S').duePaisa, 0);
    });
  });

  test('formatQuantity drops trailing zeros', () {
    expect(formatQuantity(2), '2');
    expect(formatQuantity(0.5), '0.5');
    expect(formatQuantity(2.25), '2.25');
  });

  test('ContactLauncher builds dialer, WhatsApp and maps links', () async {
    final opened = <Uri>[];
    final l = ContactLauncher(
      open: (u) async {
        opened.add(u);
        return true;
      },
    );
    await l.call('+923001234567');
    await l.whatsApp('+923001234567', text: 'Hi');
    expect(await l.openUrl('javascript:alert(1)'), isFalse);
    await l.openUrl('https://maps.app.goo.gl/x');
    expect(opened.map((u) => u.toString()), [
      'tel:+923001234567',
      'https://wa.me/923001234567?text=Hi',
      'https://maps.app.goo.gl/x',
    ]);
  });

  group('CustomerDetailScreen', () {
    late List<Uri> opened;

    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 4000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      opened = [];
      await pumpRouted(
        tester,
        const CustomerDetailScreen(customerId: 'c1'),
        stubs: [
          Routes.newOrder,
          Routes.editCustomer('c1'),
          Routes.order('o1'),
          Routes.newPaymentPath,
        ],
        overrides: [
          ...await appOverrides(),
          customerProvider('c1').overrideWithValue(AsyncData(sana)),
          customerAddressesProvider('c1').overrideWithValue(
            AsyncData([
              CustomerAddress(
                id: 'a1',
                businessId: bizId,
                customerId: 'c1',
                label: 'Home',
                addressText: 'House 12',
                area: 'DHA Phase 5',
                mapsUrl: 'https://maps.app.goo.gl/x',
                isDefault: true,
                createdAt: t0,
                updatedAt: t0,
              ),
            ]),
          ),
          customerOrdersProvider('c1').overrideWithValue(AsyncData([view()])),
          customerSummaryProvider('c1').overrideWithValue((
            customer: sana,
            orderCount: 1,
            outstandingPaisa: 280000,
            lastOrderAt: t1,
          )),
          contactLauncherProvider.overrideWithValue(
            ContactLauncher(
              open: (u) async {
                opened.add(u);
                return true;
              },
            ),
          ),
        ],
      );
    }

    testWidgets('khata, addresses, notes and order history', (tester) async {
      await pump(tester);
      expect(find.text('0300 1234567'), findsOneWidget);
      expect(find.text('Outstanding'), findsOneWidget);
      expect(find.text('Rs 2,800'), findsWidgets);
      expect(find.text('Rs 2,000'), findsOneWidget, reason: 'lifetime paid');
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Gate 2'), findsOneWidget);
      expect(find.text('CONFIRMED'), findsOneWidget);
    });

    testWidgets('call, WhatsApp and maps open the right apps', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Call'));
      await tester.tap(find.text('WhatsApp'));
      await tester.tap(find.byTooltip('Open in Maps'));
      expect(opened.map((u) => u.scheme), ['tel', 'https', 'https']);
      expect(opened[1].host, 'wa.me');
    });

    testWidgets('khata lists what is owed: record payment, remind', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('Still owed'), findsOneWidget);
      await tester.tap(find.text('Send payment reminder'));
      final text = opened.single.queryParameters['text']!;
      expect(text, contains('Rs 2,800'));
      expect(text, contains('#'));
      await tester.tap(find.text('Record payment'));
      await tester.pumpAndSettle();
      expect(find.text('stub:/payments/new?orderId=o1'), findsOneWidget);
    });

    testWidgets('offers "Same as last time"', (tester) async {
      await pump(tester);
      expect(find.text('Same as last time'), findsOneWidget);
    });

    testWidgets('"New order for Sana" carries the customer', (tester) async {
      await pump(tester);
      await tester.tap(find.text('New order for Sana'));
      await tester.pumpAndSettle();
      expect(find.text('stub:/orders/new?customerId=c1'), findsOneWidget);
    });
  });

  group('CustomerEditScreen', () {
    testWidgets('a taken phone offers to open the other customer', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await pumpRouted(
        tester,
        const CustomerEditScreen(customerId: 'new'),
        pushed: true,
        stubs: [Routes.customer('other')],
        overrides: [
          ...await appOverrides(),
          customerRepositoryProvider.overrideWithValue(_TakenPhoneRepo()),
        ],
      );
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Sana B');
      await tester.enterText(fields.at(1), '0300 1234567');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('This number belongs to Ayesha'), findsOneWidget);
      await tester.tap(find.text('Open Ayesha'));
      await tester.pumpAndSettle();
      expect(find.text('stub:/customers/other'), findsOneWidget);
    });

    testWidgets('validates name and phone', (tester) async {
      await pumpRouted(
        tester,
        const CustomerEditScreen(customerId: 'new'),
        overrides: await appOverrides(),
      );
      await tester.enterText(find.byType(TextField).at(1), '12');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a name'), findsOneWidget);
      expect(find.text('Enter a valid mobile number'), findsOneWidget);
    });
  });
}

class _TakenPhoneRepo extends CustomerRepository {
  _TakenPhoneRepo() : super(inMemoryDatabase(), businessId: bizId);

  @override
  Future<Customer> upsert(Customer model) async => throw PhoneTakenException(
    sana.copyWith(id: 'other', name: 'Ayesha'),
  );
}
