import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/features/delivery/application/delivery_list.dart';
import 'package:parchi/features/delivery/presentation/delivery_list_screen.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

final day = DateTime.utc(2026, 10, 20);

OrderEntry entry(
  int number, {
  DeliveryType type = DeliveryType.delivery,
  int? start,
  int? end,
  OrderStatus status = OrderStatus.confirmed,
  int total = 100000,
  int paid = 0,
  String? address = 'House 12, DHA',
  String? maps,
  String? phone = '+923001234567',
}) => (
  view: (
    order: minimalOrder().copyWith(
      id: 'o$number',
      orderNumber: number,
      deliveryType: type,
      deliveryDate: day,
      windowStart: start,
      windowEnd: end,
      status: status,
      totalPaisa: total,
      addressText: address,
      mapsUrl: maps,
    ),
    items: const [],
    paidPaisa: paid,
  ),
  customer: Customer(
    id: 'c$number',
    businessId: bizId,
    name: 'Customer $number',
    phone: phone,
    createdAt: t0,
    updatedAt: t0,
  ),
);

void main() {
  group('sections', () {
    test('windows in order, then no time, then pickups', () {
      final s = deliverySections([
        entry(1, type: DeliveryType.pickup),
        entry(2),
        entry(3, start: 16 * 60, end: 18 * 60),
        entry(4, start: 10 * 60, end: 12 * 60),
        entry(5, status: OrderStatus.cancelled),
      ]);
      expect(
        s.map((x) => (x.start, x.anyTime, x.pickup, x.orders.length)),
        [
          (600, false, false, 1),
          (960, false, false, 1),
          (null, true, false, 1),
          (null, false, true, 1),
        ],
      );
    });

    test('delivered stay but go last in their section', () {
      final s = deliverySections([
        entry(1, start: 600, status: OrderStatus.delivered),
        entry(2, start: 600),
      ]);
      expect(s.single.orders.map((e) => e.order.orderNumber), [2, 1]);
    });

    test('collect: balance, never negative', () {
      expect(toCollect(entry(1, paid: 40000)), 60000);
      expect(toCollect(entry(1, paid: 150000)), 0);
    });

    test('maps: saved link, else an address search', () {
      expect(
        mapsLinkFor(entry(1, maps: 'https://maps.app.goo.gl/x')),
        'https://maps.app.goo.gl/x',
      );
      expect(mapsLinkFor(entry(1)), contains('query=House+12%2C+DHA'));
      expect(mapsLinkFor(entry(1, address: null)), isNull);
    });
  });

  late List<Uri> opened;

  Future<void> pump(WidgetTester tester, List<OrderEntry> orders) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    opened = [];
    await pumpRouted(
      tester,
      DeliveryListScreen(day: day),
      pushed: true,
      stubs: ['/orders/:id'],
      overrides: [
        ...await appOverrides(),
        orderEntriesProvider.overrideWithValue(AsyncData(orders)),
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

  testWidgets('summary, sections, collect; actions open apps', (
    tester,
  ) async {
    await pump(tester, [
      entry(1024, start: 600, end: 720, paid: 20000),
      entry(1025, type: DeliveryType.pickup, total: 50000, phone: null),
    ]);
    expect(find.text('1 delivery · Rs 1,300 to collect'), findsOneWidget);
    expect(find.text('Pickup'), findsOneWidget);
    expect(find.text('#1024  Customer 1024'), findsOneWidget);
    expect(find.text('Rs 800'), findsOneWidget);
    expect(find.text('Call'), findsOneWidget); // pickup has no phone
    await tester.tap(find.text('Map').first);
    await tester.tap(find.text('Call'));
    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    // A message choice first; "Just open chat" opens the plain chat.
    expect(find.text('Out for delivery'), findsOneWidget);
    await tester.tap(find.text('Just open chat'));
    await tester.pumpAndSettle();
    expect(opened.map((u) => u.scheme), ['https', 'tel', 'https']);
    expect(opened.last.host, 'wa.me');
    await tester.tap(find.text('#1024  Customer 1024'));
    await tester.pumpAndSettle();
    expect(find.text('stub:/orders/o1024'), findsOneWidget);
  });

  testWidgets('empty day', (tester) async {
    await pump(tester, const []);
    expect(find.text('No deliveries or pickups this day.'), findsOneWidget);
  });

  testWidgets('renders in Urdu', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await pumpRouted(
      tester,
      DeliveryListScreen(day: day),
      locale: const Locale('ur'),
      overrides: [
        ...await appOverrides(),
        orderEntriesProvider.overrideWithValue(
          AsyncData([entry(1, start: 600)]),
        ),
      ],
    );
    expect(find.text('ڈیلیوری کی فہرست'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
