import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/customer_mappers.dart';
import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/features/customers/data/customer_summaries.dart';
import 'package:parchi/features/customers/presentation/customers_screen.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

Customer cust(String id, String name, {String? phone, DateTime? created}) =>
    Customer(
      id: id,
      businessId: bizId,
      name: name,
      phone: phone,
      createdAt: created ?? t0,
      updatedAt: t0,
    );

CustomerSummary summary(
  Customer c, {
  int orders = 0,
  int due = 0,
  DateTime? last,
}) => (
  customer: c,
  orderCount: orders,
  outstandingPaisa: due,
  lastOrderAt: last,
);

void main() {
  group('CustomerSummaries SQL', () {
    late AppDatabase db;
    setUp(() => db = inMemoryDatabase());
    tearDown(() => db.close());

    Order order(String id, String customerId, int total, OrderStatus status) =>
        minimalOrder().copyWith(
          id: id,
          customerId: customerId,
          totalPaisa: total,
          status: status,
        );

    Payment pay(String id, String orderId, int amount, PaymentKind kind) =>
        Payment(
          id: id,
          businessId: bizId,
          orderId: orderId,
          amountPaisa: amount,
          method: PaymentMethod.cash,
          kind: kind,
          paidAt: t0,
          createdAt: t0,
          updatedAt: t0,
        );

    test('counts and khata match the DB-04 rule', () async {
      await db.into(db.customers).insert(cust('c1', 'Sana').toRow());
      await db.into(db.customers).insert(cust('c2', 'Bilal').toRow());
      final orders = OrderRepository(db, businessId: bizId);
      final payments = PaymentRepository(db, businessId: bizId);
      await orders.upsert(order('o1', 'c1', 480000, OrderStatus.delivered));
      await orders.upsert(order('o2', 'c1', 100000, OrderStatus.confirmed));
      await orders.upsert(order('o3', 'c1', 900000, OrderStatus.cancelled));
      await payments.upsert(pay('p1', 'o1', 200000, PaymentKind.advance));
      await payments.upsert(pay('p2', 'o1', 50000, PaymentKind.refund));

      final rows = await CustomerSummaries(db, businessId: bizId).get();
      final sana = rows.firstWhere((r) => r.customer.id == 'c1');
      final bilal = rows.firstWhere((r) => r.customer.id == 'c2');

      expect(sana.orderCount, 2, reason: 'cancelled excluded');
      final khata = customerKhata(const [
        (status: OrderStatus.delivered, totalPaisa: 480000, paidPaisa: 150000),
        (status: OrderStatus.confirmed, totalPaisa: 100000, paidPaisa: 0),
        (status: OrderStatus.cancelled, totalPaisa: 900000, paidPaisa: 0),
      ]);
      expect(sana.outstandingPaisa, khata);
      expect(sana.outstandingPaisa, 430000);
      expect(sana.lastOrderAt, isNotNull);
      expect(bilal.orderCount, 0);
      expect(bilal.outstandingPaisa, 0);
      expect(bilal.lastOrderAt, isNull);
    });
  });

  group('sortCustomers', () {
    final a = summary(
      cust('a', 'Zara'),
      due: 100,
      last: DateTime.utc(2026, 10),
    );
    final b = summary(
      cust('b', 'ali'),
      due: 900,
      last: DateTime.utc(2026, 10, 9),
    );
    final c = summary(cust('c', 'Bilal', created: DateTime.utc(2026, 10, 5)));

    List<String> ids(CustomerSort s) =>
        sortCustomers([a, b, c], s).map((r) => r.customer.id).toList();

    test('recent: latest order first, never-ordered last', () {
      expect(ids(CustomerSort.recent), ['b', 'a', 'c']);
    });
    test('name A–Z, case-insensitive', () {
      expect(ids(CustomerSort.name), ['b', 'c', 'a']);
    });
    test('most due first', () {
      expect(ids(CustomerSort.mostDue), ['b', 'a', 'c']);
    });
  });

  group('CustomersScreen', () {
    Future<void> pump(WidgetTester tester, List<CustomerSummary> rows) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await pumpRouted(
        tester,
        const CustomersScreen(),
        stubs: [Routes.customer('a'), Routes.editCustomer(Routes.newId)],
        overrides: [
          ...await appOverrides(),
          customerSummariesProvider.overrideWithValue(AsyncData(rows)),
        ],
      );
    }

    final rows = [
      summary(
        cust('a', 'Ayesha Khan', phone: '+923001234567'),
        orders: 3,
        due: 280000,
        last: t1,
      ),
      summary(cust('b', 'Bilal'), orders: 1),
    ];

    testWidgets('rows: name, local phone, orders, due in stamp colour', (
      tester,
    ) async {
      await pump(tester, rows);
      expect(find.text('Ayesha Khan'), findsOneWidget);
      expect(find.text('0300 1234567'), findsOneWidget);
      expect(find.text('3 orders'), findsOneWidget);
      expect(find.text('Rs 2,800'), findsOneWidget);
      expect(find.text('Due'), findsOneWidget, reason: 'only when > 0');
    });

    testWidgets('search by typo or phone digits', (tester) async {
      await pump(tester, rows);
      await tester.enterText(find.byType(TextField), 'aisha');
      await tester.pumpAndSettle();
      expect(find.text('Bilal'), findsNothing);
      await tester.enterText(find.byType(TextField), '1234567');
      await tester.pumpAndSettle();
      expect(find.text('Ayesha Khan'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'nobody');
      await tester.pumpAndSettle();
      expect(find.text('No customers match your search.'), findsOneWidget);
    });

    testWidgets('empty state and add', (tester) async {
      await pump(tester, const []);
      expect(find.text('No customers yet'), findsOneWidget);
      await tester.tap(find.text('Add customer').last);
      await tester.pumpAndSettle();
      expect(find.text('stub:/customers/new/edit'), findsOneWidget);
    });

    testWidgets('tap opens the customer', (tester) async {
      await pump(tester, rows);
      await tester.tap(find.text('Ayesha Khan'));
      await tester.pumpAndSettle();
      expect(find.text('stub:/customers/a'), findsOneWidget);
    });
  });
}
