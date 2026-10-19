import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';
import 'package:parchi/core/widgets/stamp_dots.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/presentation/orders_calendar_screen.dart';

import '../../helpers/pump_widget.dart';
import 'orders_feed_test.dart' show ayesha, order;

void main() {
  final now = DateTime.utc(2026, 10, 19, 5);
  final d19 = DateTime.utc(2026, 10, 19);
  final d21 = DateTime.utc(2026, 10, 21);

  List<OrderEntry> sample() => joinOrders(
    [
      order('a', 1001, day: d19, customerId: 'c1'),
      order('b', 1002, day: d19),
      order('x', 1003, day: d19, status: OrderStatus.cancelled),
      order('c', 1004, day: d21),
      order('u', 1005),
    ],
    const [],
    const [],
    [ayesha],
  );

  test('month cells start on the right weekday', () {
    final oct = DateTime.utc(2026, 10); // 1 Oct 2026 is a Thursday
    expect(monthCells(oct, 0).takeWhile((c) => c == null), hasLength(4));
    expect(monthCells(oct, 1).takeWhile((c) => c == null), hasLength(3));
    expect(monthCells(oct, 0).whereType<DateTime>(), hasLength(31));
    expect(
      monthCells(DateTime.utc(2026, 2), 1).whereType<DateTime>(),
      hasLength(28),
    );
  });

  test('entriesByDay skips cancelled and undated orders', () {
    final m = entriesByDay(sample());
    expect(m[d19], hasLength(2));
    expect(m[d21], hasLength(1));
    expect(m.length, 2);
  });

  Future<void> pump(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
  }) => pumpRouted(
    tester,
    OrdersCalendarScreen(now: now),
    locale: locale,
    overrides: [orderEntriesProvider.overrideWithValue(AsyncData(sample()))],
  );

  testWidgets('dots per day; tapping a day shows its slips', (tester) async {
    await pump(tester);
    expect(find.text('October 2026'), findsOneWidget);
    final dots = tester
        .widgetList<StampDots>(find.byType(StampDots))
        .where((d) => d.count > 0)
        .map((d) => d.count);
    expect(dots, [2, 1]);

    await tester.tap(find.text('19'));
    await tester.pumpAndSettle();
    expect(find.text('Today · 2 orders'), findsOneWidget);
    expect(find.byType(ParchiSlip), findsNWidgets(2));
  });

  testWidgets('an empty day says so; months move', (tester) async {
    await pump(tester);
    await tester.tap(find.text('5'));
    await tester.pumpAndSettle();
    expect(find.text('No orders on this day.'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10)); // dismiss sheet
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('Urdu lays the grid out right to left', (tester) async {
    await pump(tester, locale: const Locale('ur'));
    final one = tester.getCenter(find.text('1'));
    final two = tester.getCenter(find.text('2'));
    expect(one.dy, two.dy, reason: 'same week row');
    expect(one.dx, greaterThan(two.dx));
    expect(tester.takeException(), isNull);
  });
}
