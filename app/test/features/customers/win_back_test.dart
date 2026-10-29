import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/messaging.dart';
import 'package:parchi/features/customers/data/customer_summaries.dart';
import 'package:parchi/features/customers/data/win_back_queries.dart';
import 'package:parchi/features/customers/domain/win_back.dart';
import 'package:parchi/features/customers/presentation/win_back_screen.dart';
import 'package:parchi/features/messages/application/message_sender.dart';
import 'package:parchi/features/messages/application/order_messages.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';
import 'customers_list_test.dart' show cust, summary;

class _Sender extends Mock implements MessageSender {}

final now = DateTime.utc(2026, 10, 29, 12);

final List<CustomerSummary> customers = [
  summary(
    cust('a', 'Zara', phone: '+923001234567'),
    orders: 3,
    last: now.subtract(const Duration(days: 2)),
  ),
  summary(
    cust('b', 'Ali'),
    orders: 1,
    last: now.subtract(const Duration(days: 60)),
  ),
  summary(
    cust('c', 'bilal', phone: '+923009999999'),
    orders: 5,
    last: now.subtract(const Duration(days: 90)),
  ),
  summary(cust('d', 'Never ordered')),
];

const orderDays = <OrderDay>[
  (customerId: 'a', day: '2026-03-30'),
  (customerId: 'b', day: '2026-03-31'),
  (customerId: 'c', day: '2026-04-02'),
  (customerId: 'd', day: '2025-03-30'),
];

List<String> names(List<CustomerSummary> rows) => [
  for (final r in rows) r.customer.name,
];

MessageTemplate template(String id, TemplateKind kind, String body) =>
    MessageTemplate(
      id: id,
      businessId: bizId,
      kind: kind,
      language: 'en',
      title: id,
      body: body,
      createdAt: t0,
      updatedAt: t0,
    );

void main() {
  group('winBackCustomers', () {
    test('regulars have 3 or more orders, A–Z', () {
      expect(
        names(
          winBackCustomers(WinBackSegment.regulars, customers, now: now),
        ),
        ['bilal', 'Zara'],
      );
    });

    test('not seen: last order 60+ days ago; never-ordered left out', () {
      expect(
        names(winBackCustomers(WinBackSegment.notSeen, customers, now: now)),
        ['Ali', 'bilal'],
      );
    });

    test('season: an order day inside the range, bounds included', () {
      expect(
        names(
          winBackCustomers(
            WinBackSegment.season,
            customers,
            now: now,
            orderDays: orderDays,
            season: (start: '2026-03-30', end: '2026-04-01'),
          ),
        ),
        ['Ali', 'Zara'],
      );
    });

    test('season with no range is empty', () {
      expect(
        winBackCustomers(
          WinBackSegment.season,
          customers,
          now: now,
          orderDays: orderDays,
        ),
        isEmpty,
      );
    });
  });

  testWidgets('pick regulars, send one, skip one, done', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final sender = _Sender();
    when(
      () => sender.send(
        phone: any(named: 'phone'),
        text: any(named: 'text'),
        customerId: any(named: 'customerId'),
        kind: any(named: 'kind'),
      ),
    ).thenAnswer((_) async {});
    await pumpRouted(
      tester,
      WinBackScreen(clock: () => now),
      overrides: [
        ...await appOverrides(),
        customerSummariesProvider.overrideWithValue(AsyncData(customers)),
        orderDaysProvider.overrideWithValue(const AsyncData(orderDays)),
        currentBusinessProvider.overrideWithValue(AsyncData(fullBusiness())),
        templatesProvider.overrideWithValue(
          AsyncData([
            template('t1', TemplateKind.winBack, 'Hi {customer_name}!'),
            template('t2', TemplateKind.thankYou, 'Thanks'),
          ]),
        ),
        messageSenderProvider.overrideWithValue(sender),
      ],
    );

    expect(find.text('Choose dates'), findsWidgets);
    expect(find.text('t2 · English'), findsNothing);
    await tester.tap(find.text('Regulars (3+ orders)'));
    await tester.pump();
    expect(find.text('2 customers'), findsNWidgets(2));
    await tester.tap(find.text('Start sending'));
    await tester.pump();

    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.text('Hi bilal!'), findsOneWidget);
    await tester.tap(find.text('Open WhatsApp'));
    await tester.pump();
    verify(
      () => sender.send(
        phone: '+923009999999',
        text: 'Hi bilal!',
        customerId: 'c',
        kind: TemplateKind.winBack,
      ),
    ).called(1);
    expect(find.text('Opened — open again'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(find.text('2 of 2'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(find.text('All done! 1 message opened.'), findsOneWidget);
  });
}
