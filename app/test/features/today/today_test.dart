import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/sync/sync_status.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';
import 'package:parchi/core/widgets/sync_dot.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/today/application/today.dart';
import 'package:parchi/features/today/presentation/today_screen.dart';

import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';
import '../orders/orders_feed_test.dart' show ayesha, order, pay;

void main() {
  // Monday 19 Oct 2026, 10:00 in Karachi.
  final now = DateTime.utc(2026, 10, 19, 5);
  final today = DateTime.utc(2026, 10, 19);
  final tomorrow = DateTime.utc(2026, 10, 20);
  final yesterday = DateTime.utc(2026, 10, 18);

  List<OrderEntry> sample() => joinOrders(
    [
      order('m', 1001, day: today, window: 600, customerId: 'c1'),
      order('a', 1002, day: today, window: 840, total: 200000),
      order('p', 1003, day: today, type: DeliveryType.pickup),
      order('any', 1004, day: today),
      order('x', 1005, day: today, status: OrderStatus.cancelled),
      order('late', 1006, day: yesterday),
      order('t', 1007, day: tomorrow),
      order('tc', 1008, day: tomorrow, status: OrderStatus.confirmed),
    ],
    const [],
    [pay('m', 100000)],
    [ayesha],
  );

  group('logic', () {
    test('glance: orders, pending deliveries, first time, to collect', () {
      final g = glanceFor(ordersForDay(sample(), today));
      expect(g.orders, 4); // cancelled excluded
      expect(g.deliveries, 3); // pickup excluded
      expect(g.firstDeliveryAt, 600);
      expect(g.toCollectPaisa, 0 + 200000 + 100000 + 100000);
    });

    test('attention: overdue and tomorrow unconfirmed', () {
      final a = attentionFor(sample(), drafts: 2, now: now);
      expect(a.drafts, 2);
      expect(a.overdue, 1); // yesterday's
      expect(a.tomorrowUnconfirmed, 1);
    });

    test('groups by preset window, then any time, then pickup', () {
      final g = groupByWindow(
        ordersForDay(sample(), today),
        defaultTimeWindows,
      );
      expect(g.map((x) => x.window), [
        defaultTimeWindows[0],
        defaultTimeWindows[1],
        null,
        null,
      ]);
      expect(g.last.pickup, isTrue);
      expect(g[2].entries.single.order.id, 'any');
    });
  });

  Future<void> pump(
    WidgetTester tester,
    List<OrderEntry> entries, {
    int drafts = 0,
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await pumpRouted(
      tester,
      TodayScreen(now: now),
      locale: locale,
      stubs: ['/capture/queue', '/orders', '/orders/new', '/today/prep/:d'],
      overrides: [
        orderEntriesProvider.overrideWithValue(AsyncData(entries)),
        currentBusinessProvider.overrideWith(
          (ref) => Stream.value(fullBusiness().copyWith(deletedAt: null)),
        ),
        waitingDraftsProvider.overrideWith((ref) => Stream.value(drafts)),
        syncStateProvider.overrideWith(
          (ref) => Stream.value(const SyncPending(3)),
        ),
      ],
    );
  }

  testWidgets('greeting, glance, attention and window groups', (
    tester,
  ) async {
    await pump(tester, sample(), drafts: 2);
    expect(find.text('Good morning, Sana'), findsOneWidget);
    expect(find.text('Monday 19 October'), findsOneWidget);
    expect(find.textContaining('4 orders'), findsOneWidget);
    expect(find.textContaining('3 deliveries, first at'), findsOneWidget);
    expect(find.textContaining('to collect'), findsOneWidget);
    expect(find.text('Needs attention'), findsOneWidget);
    expect(find.text('2 orders waiting for review'), findsOneWidget);
    expect(find.text('1 order overdue'), findsOneWidget);
    expect(find.text('1 tomorrow not confirmed'), findsOneWidget);
    expect(find.text('9 am–12 pm'), findsOneWidget);
    expect(find.text('Pickup'), findsWidgets);
    expect(find.byType(ParchiSlip), findsNWidgets(4));
    expect(find.byType(SyncDot), findsOneWidget);
  });

  testWidgets('tomorrow row switches the day', (tester) async {
    await pump(tester, sample());
    await tester.tap(find.text('1 tomorrow not confirmed'));
    await tester.pumpAndSettle();
    expect(find.text('Tuesday 20 October'), findsOneWidget);
    expect(find.byType(ParchiSlip), findsNWidgets(2));
  });

  testWidgets('drafts row opens the capture queue', (tester) async {
    await pump(tester, sample(), drafts: 1);
    await tester.tap(find.text('1 order waiting for review'));
    await tester.pumpAndSettle();
    expect(find.text('stub:/capture/queue'), findsOneWidget);
  });

  testWidgets('empty day: chai and an add button', (tester) async {
    await pump(tester, const []);
    expect(find.text('No orders for today'), findsOneWidget);
    expect(find.text('Enjoy the chai.'), findsOneWidget);
    expect(find.text('Needs attention'), findsNothing);
    await tester.tap(find.text('Add order'));
    await tester.pumpAndSettle();
    expect(find.text('stub:/orders/new'), findsOneWidget);
  });

  testWidgets('prep list opens for the selected day', (tester) async {
    await pump(tester, sample());
    await tester.tap(find.text('Prep list'));
    await tester.pumpAndSettle();
    expect(find.text('stub:/today/prep/2026-10-19'), findsOneWidget);
  });

  testWidgets('renders in Urdu', (tester) async {
    await pump(tester, sample(), locale: const Locale('ur'));
    expect(tester.takeException(), isNull);
    expect(find.text('صبح بخیر، Sana'), findsOneWidget);
  });
}
