import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/features/delivery/presentation/delivered_sheet.dart';
import 'package:parchi/features/orders/data/order_service.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';
import 'delivery_list_test.dart' show entry;

class _FakeService extends OrderService {
  _FakeService() : super(db: inMemoryDatabase(), businessId: bizId);
  final calls = <String>[];
  @override
  Future<Order> deliver(String orderId, {int cashPaisa = 0}) async {
    calls.add('$orderId $cashPaisa');
    return minimalOrder();
  }
}

void main() {
  group('OrderService.deliver', () {
    late AppDatabase db;
    late OrderService service;

    setUp(() async {
      db = inMemoryDatabase();
      service = OrderService(db: db, businessId: bizId);
      await service.orders.upsert(
        minimalOrder().copyWith(
          id: 'o1',
          status: OrderStatus.confirmed,
          customerId: 'c1',
          totalPaisa: 280000,
        ),
      );
    });
    tearDown(() => db.close());

    test('cash collected: Delivered and a final cash payment', () async {
      await service.deliver('o1', cashPaisa: 280000);
      final o = (await service.orders.getById('o1'))!;
      expect(o.status, OrderStatus.delivered);
      expect(o.deliveredAt, isNotNull);
      expect(o.paymentStatus, PaymentStatus.paid);
      final p = (await service.payments.watchForOrder('o1').first).single;
      expect(
        (p.method, p.kind, p.amountPaisa, p.customerId),
        (PaymentMethod.cash, PaymentKind.finalPayment, 280000, 'c1'),
      );
    });

    test('not collected: Delivered, no payment', () async {
      await service.deliver('o1');
      expect(
        (await service.orders.getById('o1'))!.status,
        OrderStatus.delivered,
      );
      expect(await service.payments.watchForOrder('o1').first, isEmpty);
    });
  });

  late _FakeService service;

  Future<void> open(WidgetTester tester, {int paid = 0}) async {
    service = _FakeService();
    late WidgetRef captured;
    late BuildContext ctx;
    await pumpRouted(
      tester,
      Consumer(
        builder: (context, ref, _) {
          captured = ref;
          ctx = context;
          return const Scaffold(body: Text('list'));
        },
      ),
      overrides: [
        ...await appOverrides(),
        orderServiceProvider.overrideWithValue(service),
      ],
    );
    final e = entry(1024, total: 280000, paid: paid);
    // Not awaited: the sheet stays open while the test taps.
    // ignore: unawaited_futures
    markDelivered(ctx, captured, e);
    await tester.pumpAndSettle();
  }

  testWidgets('yes, full', (tester) async {
    await open(tester);
    expect(find.text('Collected Rs 2,800 cash?'), findsOneWidget);
    await tester.tap(find.text('Yes, full'));
    await tester.pumpAndSettle();
    expect(service.calls, ['o1024 280000']);
    expect(find.text('Order #1024 delivered'), findsOneWidget);
  });

  testWidgets('different amount', (tester) async {
    await open(tester);
    await tester.tap(find.text('Different amount'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '2500');
    await tester.pump();
    await tester.tap(find.text('Mark delivered'));
    await tester.pumpAndSettle();
    expect(service.calls, ['o1024 250000']);
  });

  testWidgets('not collected', (tester) async {
    await open(tester);
    await tester.tap(find.text('Not collected'));
    await tester.pumpAndSettle();
    expect(service.calls, ['o1024 0']);
  });

  testWidgets('already paid: just confirm', (tester) async {
    await open(tester, paid: 280000);
    expect(find.textContaining('cash?'), findsNothing);
    await tester.tap(find.text('Mark delivered'));
    await tester.pumpAndSettle();
    expect(service.calls, ['o1024 0']);
  });

  testWidgets('dismissed: nothing happens', (tester) async {
    await open(tester);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(service.calls, isEmpty);
  });
}
