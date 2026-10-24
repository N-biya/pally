import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/features/insights/data/insights_queries.dart';
import 'package:parchi/features/insights/domain/insights.dart';
import 'package:parchi/features/insights/presentation/insights_screen.dart';
import 'package:parchi/features/insights/presentation/widgets/insights_charts.dart';
import 'package:parchi/features/insights/presentation/widgets/profit_section.dart';

import '../../helpers/pump_widget.dart';

final now = DateTime.utc(2026, 10, 22, 7);

Insights sample(DayRange range) => (
  range: range,
  revenuePaisa: 8640000,
  orderCount: 54,
  deliveredCount: 54,
  averageOrderPaisa: 160000,
  outstandingPaisa: 920000,
  bestSellers: [
    (name: 'Brownies', variantName: null, quantity: 30, revenuePaisa: 900000),
    (
      name: 'Chocolate cake',
      variantName: '2 lb',
      quantity: 12,
      revenuePaisa: 3600000,
    ),
  ],
  topCustomers: [
    (customerId: 'c1', name: 'Sana', orderCount: 6, spentPaisa: 1200000),
  ],
  repeatRate: 0.5,
  ordersByWeekday: [8, 6, 7, 9, 12, 7, 5],
);

void main() {
  final asked = <DayRange>[];
  Future<void> pump(WidgetTester tester, {Locale? locale}) async {
    asked.clear();
    await pumpRouted(
      tester,
      InsightsScreen(now: now),
      locale: locale ?? const Locale('en'),
      stubs: [Routes.customers, Routes.customer('c1')],
      overrides: [
        profitProvider.overrideWith(
          (ref, today) => Stream.value([
            for (var m = 5; m <= 10; m++)
              (
                month: DateTime.utc(2026, m),
                revenuePaisa: 100000 * m,
                expensesPaisa: m == 9 ? 1500000 : 200000,
              ),
          ]),
        ),
        insightsProvider.overrideWith((ref, range) {
          asked.add(range);
          return Stream.value(sample(range));
        }),
      ],
    );
  }

  testWidgets('ledger for this month, best sellers sort toggle', (
    tester,
  ) async {
    await pump(tester);
    expect(asked.last, (
      from: DateTime.utc(2026, 10),
      to: DateTime.utc(2026, 10, 22),
    ));
    expect(find.text('October so far'), findsOneWidget);
    expect(find.text('Rs 86,400'), findsOneWidget);
    expect(find.text('54'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('By quantity'), 200);
    BestSeller first() => tester
        .widget<BestSellerBars>(find.byType(BestSellerBars))
        .sellers
        .first;
    expect(first().name, 'Brownies');
    await tester.tap(find.text('By quantity'));
    await tester.pumpAndSettle();
    expect(first().name, 'Chocolate cake');
  });

  testWidgets('week period starts Monday', (tester) async {
    await pump(tester);
    await tester.tap(find.text('This week').first);
    await tester.pumpAndSettle();
    expect(asked.last.from, DateTime.utc(2026, 10, 19));
  });

  testWidgets('outstanding and top customer navigate', (tester) async {
    await pump(tester);
    await tester.scrollUntilVisible(find.text('Sana'), 200);
    await tester.tap(find.text('Sana'));
    await tester.pumpAndSettle();
    expect(find.text('stub:${Routes.customer('c1')}'), findsOneWidget);
  });

  testWidgets('Urdu lays out RTL without overflow', (tester) async {
    await pump(tester, locale: const Locale('ur'));
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.byType(BusiestDaysChart), 200);
    expect(tester.takeException(), isNull);
    expect(
      Directionality.of(tester.element(find.byType(BusiestDaysChart))),
      TextDirection.rtl,
    );
  });

  testWidgets('profit by month: chart and this month ledger', (
    tester,
  ) async {
    await pump(tester);
    await tester.scrollUntilVisible(find.byType(ProfitChart), 300);
    expect(find.text('Profit by month'), findsOneWidget);
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('Rs 8,000'), findsOneWidget, reason: '10,000 − 2,000');
    final chart = tester.widget<ProfitChart>(find.byType(ProfitChart));
    expect(chart.months[4].profitPaisa, -600000);
  });
}
