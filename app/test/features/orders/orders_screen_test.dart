import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/data/order_service.dart';
import 'package:parchi/features/orders/presentation/orders_screen.dart';

import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';
import 'orders_feed_test.dart' show ayesha, item, order;

/// Records status changes; no database.
class _FakeService extends OrderService {
  _FakeService() : super(db: inMemoryDatabase(), businessId: bizId);

  final calls = <String>[];

  @override
  Future<Order> transition(
    String orderId,
    OrderStatus to, {
    String? reason,
  }) async {
    calls.add('$orderId→${to.name}${reason == null ? '' : ':$reason'}');
    return minimalOrder();
  }

  @override
  Future<Order> undoTransition(Order before) async {
    calls.add('undo ${before.id}→${before.status.name}');
    return before;
  }
}

void main() {
  // Monday 19 Oct 2026, 10:00 in Karachi.
  final now = DateTime.utc(2026, 10, 19, 5);
  final today = DateTime.utc(2026, 10, 19);
  final tomorrow = DateTime.utc(2026, 10, 20);
  late _FakeService service;

  Future<void> pump(WidgetTester tester, List<OrderEntry> entries) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    service = _FakeService();
    await pumpRouted(
      tester,
      OrdersScreen(now: now),
      stubs: ['/orders/:id', '/orders/:id/edit', '/orders/new'],
      overrides: [
        orderEntriesProvider.overrideWithValue(AsyncData(entries)),
        orderServiceProvider.overrideWithValue(service),
      ],
    );
  }

  List<OrderEntry> sample() => joinOrders(
    [
      order('a', 1001, day: today, customerId: 'c1', total: 320000),
      order('b', 1002, day: tomorrow, type: DeliveryType.pickup),
      order('c', 1003, day: today, status: OrderStatus.delivered),
    ],
    [item('a', 'Chocolate cake'), item('b', 'Biryani')],
    const [],
    [ayesha],
  );

  testWidgets('upcoming groups by day with count and sum', (tester) async {
    await pump(tester, sample());
    expect(find.text('Today · Mon 19 Oct · 1 order'), findsOneWidget);
    expect(find.text('Tomorrow · Tue 20 Oct · 1 order'), findsOneWidget);
    expect(find.byType(ParchiSlip), findsNWidgets(2)); // delivered hidden
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.byType(ParchiSlip), findsNWidgets(3));
  });

  testWidgets('filter chips and search narrow the list', (tester) async {
    await pump(tester, sample());
    await tester.tap(find.widgetWithText(FilterChip, 'Pickup'));
    await tester.pumpAndSettle();
    expect(find.byType(ParchiSlip), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Pickup'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Search orders'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ayesha');
    await tester.pumpAndSettle();
    expect(find.byType(ParchiSlip), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'nothing like this');
    await tester.pumpAndSettle();
    expect(find.text('No orders match.'), findsOneWidget);
  });

  testWidgets('swipe advances with undo', (tester) async {
    await pump(tester, sample());
    await tester.drag(find.byType(ParchiSlip).first, const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(service.calls, ['a→confirmed']);
    expect(find.text('#1001 is now Confirmed'), findsOneWidget);
    expect(find.byType(ParchiSlip), findsNWidgets(2)); // slip stays
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(service.calls.last, 'undo a→newOrder');
  });

  testWidgets('long-press: cancel needs a reason', (tester) async {
    await pump(tester, sample());
    await tester.longPress(find.byType(ParchiSlip).first);
    await tester.pumpAndSettle();
    expect(find.text('Mark Confirmed'), findsOneWidget);
    await tester.tap(find.text('Cancel order'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel order').last);
    await tester.pumpAndSettle();
    expect(find.text('Add a reason so you remember later'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Changed plans');
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel order').last);
    await tester.pumpAndSettle();
    expect(service.calls, ['a→cancelled:Changed plans']);
  });

  testWidgets('empty state with the share tip', (tester) async {
    await pump(tester, const []);
    expect(find.text('No orders yet'), findsOneWidget);
    expect(find.textContaining('long-press the message'), findsOneWidget);
  });

  testWidgets('2,000 orders build lazily and scroll', (tester) async {
    final many = joinOrders(
      [
        for (var i = 0; i < 2000; i++)
          order('o$i', 1000 + i, day: today.add(Duration(days: i % 90))),
      ],
      const [],
      const [],
      const [],
    );
    await pump(tester, many);
    expect(find.byType(ParchiSlip).evaluate().length, lessThan(30));
    await tester.fling(
      find.byType(ListView).last,
      const Offset(0, -3000),
      3000,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
