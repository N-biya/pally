import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/features/orders/application/order_detail.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/data/order_service.dart';
import 'package:parchi/features/orders/presentation/order_detail_screen.dart';

import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';
import 'orders_feed_test.dart' show ayesha, pay;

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
  Future<void> delete(String orderId) async => calls.add('delete $orderId');

  @override
  Future<Order> duplicate(String orderId, DateTime date) async {
    calls.add('duplicate $orderId');
    return minimalOrder().copyWith(id: 'copy', orderNumber: 1099);
  }
}

void main() {
  final now = DateTime.utc(2026, 10, 19, 5);
  late _FakeService service;
  late List<Uri> opened;

  Order base() => minimalOrder().copyWith(
    id: 'o1',
    orderNumber: 1024,
    customerId: 'c1',
    deliveryDate: DateTime.utc(2026, 10, 20),
    windowStart: 16 * 60,
    windowEnd: 18 * 60,
    addressText: 'House 12, DHA',
    subtotalPaisa: 320000,
    deliveryChargePaisa: 20000,
    discountPaisa: 10000,
    totalPaisa: 330000,
    rawMessage: 'Assalam o alaikum, 2 pound chocolate cake',
  );

  Future<void> pump(
    WidgetTester tester, {
    Order? order,
    List<Payment> payments = const [],
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    service = _FakeService();
    opened = [];
    final entries = order == null
        ? <OrderEntry>[]
        : joinOrders(
            [order],
            [
              OrderItem(
                id: 'i1',
                businessId: bizId,
                orderId: 'o1',
                itemName: 'Chocolate cake',
                variantName: '2 lb',
                quantity: 1,
                unitPricePaisa: 320000,
                lineTotalPaisa: 320000,
                customNote: 'Happy Birthday Ali',
                createdAt: t0,
                updatedAt: t0,
              ),
            ],
            payments,
            [ayesha.copyWith(phone: '+923001234567')],
          );
    await pumpRouted(
      tester,
      OrderDetailScreen(orderId: 'o1', now: now),
      locale: locale,
      stubs: ['/orders', '/orders/:id', '/orders/:id/edit', '/payments/new'],
      overrides: [
        orderEntriesProvider.overrideWithValue(AsyncData(entries)),
        orderPaymentsProvider('o1').overrideWith(
          (ref) => Stream.value(payments),
        ),
        orderServiceProvider.overrideWithValue(service),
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

  testWidgets('shows items, delivery, money and original message', (
    tester,
  ) async {
    await pump(tester, order: base(), payments: [pay('o1', 100000)]);
    expect(find.text('Order #1024'), findsOneWidget);
    expect(find.text('Chocolate cake (2 lb)'), findsWidgets);
    expect(find.text('Happy Birthday Ali'), findsOneWidget);
    expect(find.text('Tuesday 20 October'), findsOneWidget);
    expect(find.text('4–6 pm'), findsWidgets);
    expect(find.text('Rs 3,300'), findsWidgets); // total
    expect(find.text('Rs 2,300'), findsWidgets); // due
    expect(find.text('-Rs 100'), findsOneWidget); // discount
    expect(find.textContaining('Cash ·'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Original message'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Original message'), findsOneWidget);
    await tester.tap(find.text('Original message'));
    await tester.pumpAndSettle();
    expect(find.text('Assalam o alaikum, 2 pound chocolate cake'), findsOne);
  });

  testWidgets('footer advances; rail ghost advances', (tester) async {
    await pump(tester, order: base());
    await tester.tap(find.text('Mark Confirmed'));
    await tester.pumpAndSettle();
    expect(service.calls, ['o1→confirmed']);
    await tester.tap(find.byTooltip('Mark Confirmed'));
    await tester.pumpAndSettle();
    expect(service.calls, ['o1→confirmed', 'o1→confirmed']);
  });

  testWidgets('address opens Maps; WhatsApp opens the chat', (tester) async {
    await pump(tester, order: base());
    await tester.tap(find.text('House 12, DHA').last);
    await tester.pumpAndSettle();
    expect(opened.single.host, 'www.google.com');
    expect(opened.single.queryParameters['query'], 'House 12, DHA');
    // No templates in this test: falls back to the plain chat. The
    // template lookup hits Drift, so let real time pass.
    await tester.runAsync(() async {
      await tester.tap(find.text('Send on WhatsApp'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(opened.last.toString(), 'https://wa.me/923001234567');
  });

  testWidgets('overflow: cancel with reason, delete with confirm', (
    tester,
  ) async {
    await pump(tester, order: base());
    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel order'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'No show');
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel order').last);
    await tester.pumpAndSettle();
    expect(service.calls, ['o1→cancelled:No show']);

    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete order'));
    await tester.pumpAndSettle();
    // Destructive confirm needs a second tap.
    await tester.tap(find.widgetWithText(FilledButton, 'Delete order'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Tap again to confirm'));
    await tester.pumpAndSettle();
    expect(service.calls.last, 'delete o1');
    expect(find.text('stub:/orders'), findsOneWidget);
  });

  testWidgets('duplicate asks for a date and opens the copy', (tester) async {
    await pump(tester, order: base());
    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duplicate'));
    await tester.pumpAndSettle();
    expect(find.text('Date for the new order'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(service.calls, ['duplicate o1']);
    expect(find.text('stub:/orders/copy'), findsOneWidget);
  });

  testWidgets('a cancelled order shows its reason, no advance', (
    tester,
  ) async {
    await pump(
      tester,
      order: base().copyWith(
        status: OrderStatus.cancelled,
        cancelledReason: 'No show',
      ),
    );
    expect(find.text('Cancelled: No show'), findsOneWidget);
    expect(find.textContaining('Mark '), findsNothing);
  });

  testWidgets('a deleted order says so', (tester) async {
    await pump(tester);
    expect(find.text('This order no longer exists.'), findsOneWidget);
  });

  testWidgets('renders in Urdu', (tester) async {
    await pump(tester, order: base(), locale: const Locale('ur'));
    expect(tester.takeException(), isNull);
    expect(find.text('آرڈر #1024'), findsOneWidget);
  });
}
