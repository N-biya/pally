import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/features/payments/application/payment_form.dart';
import 'package:parchi/features/payments/presentation/record_payment_screen.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

class _FakePayments extends PaymentRepository {
  _FakePayments() : super(inMemoryDatabase(), businessId: bizId);
  final saved = <Payment>[];
  final deleted = <String>[];
  Payment? duplicate;

  @override
  Future<Payment> upsert(Payment model) async {
    saved.add(model);
    return model;
  }

  @override
  Future<void> softDelete(String id) async => deleted.add(id);

  @override
  Future<Payment?> findByTransactionRef(
    String ref, {
    String? excludeId,
  }) async => ref.trim().isEmpty ? null : duplicate;
}

class _FakeOrders extends OrderRepository {
  _FakeOrders() : super(inMemoryDatabase(), businessId: bizId);
  @override
  Future<Order?> getById(String id) async =>
      minimalOrder().copyWith(id: id, orderNumber: 1011);
}

final Order order = minimalOrder().copyWith(
  id: 'o1',
  orderNumber: 1024,
  customerId: 'c1',
  totalPaisa: 280000,
);

Payment existing() => Payment(
  id: 'pay1',
  businessId: bizId,
  orderId: 'o1',
  amountPaisa: 50000,
  method: PaymentMethod.easypaisa,
  kind: PaymentKind.advance,
  transactionRef: 'TX1',
  paidAt: t0,
  createdAt: t0,
  updatedAt: t0,
);

void main() {
  late _FakePayments payments;

  Future<void> pump(
    WidgetTester tester, {
    int paid = 0,
    Payment? edit,
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    payments = _FakePayments();
    await pumpRouted(
      tester,
      RecordPaymentScreen(orderId: 'o1', paymentId: edit?.id),
      pushed: true,
      locale: locale,
      stubs: ['/orders/:id'],
      overrides: [
        ...await appOverrides(),
        paymentSeedProvider.overrideWith(
          (ref, key) async => (order: order, paidPaisa: paid, existing: edit),
        ),
        paymentRepositoryProvider.overrideWithValue(payments),
        orderRepositoryProvider.overrideWithValue(_FakeOrders()),
      ],
    );
  }

  testWidgets('header, full due chip, save', (tester) async {
    await pump(tester, paid: 50000);
    expect(find.text('Order #1024'), findsOneWidget);
    expect(find.textContaining('2,800'), findsWidgets); // total
    await tester.tap(find.text('Full due (Rs 2,300)'));
    await tester.pumpAndSettle();
    expect(find.text('2300'), findsOneWidget);
    await tester.tap(find.text('JazzCash'));
    await tester.enterText(
      find.descendant(
        of: find.byType(TextField).at(1).hitTestable(),
        matching: find.byType(EditableText),
      ),
      ' TX-9 ',
    );
    await tester.tap(find.text('Save payment'));
    await tester.pumpAndSettle();
    final p = payments.saved.single;
    expect(p.amountPaisa, 230000);
    expect(p.kind, PaymentKind.finalPayment);
    expect(p.method, PaymentMethod.jazzcash);
    expect(p.transactionRef, 'TX-9');
    expect(p.orderId, 'o1');
    expect(p.customerId, 'c1');
    expect(find.text('Payment saved'), findsOneWidget);
  });

  testWidgets('first payment defaults to advance; half chip', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Half (Rs 1,400)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save payment'));
    await tester.pumpAndSettle();
    expect(payments.saved.single.amountPaisa, 140000);
    expect(payments.saved.single.kind, PaymentKind.advance);
  });

  testWidgets('no amount: says so, nothing saved', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Save payment'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the amount received.'), findsOneWidget);
    expect(payments.saved, isEmpty);
  });

  testWidgets('reused transaction ID is blocked, no way to save (PAY-7)', (
    tester,
  ) async {
    await pump(tester);
    payments.duplicate = existing().copyWith(amountPaisa: 200000);
    await tester.enterText(find.byType(TextField).first, '500');
    await tester.enterText(find.byType(TextField).at(1), 'TX1');
    await tester.tap(find.text('Save payment'));
    await tester.pumpAndSettle();
    expect(find.text('Transaction ID already used'), findsOneWidget);
    expect(find.textContaining('order #1011 (Rs 2,000'), findsOneWidget);
    expect(find.text('Save anyway'), findsNothing);

    // Change the ID: back to the form, still nothing saved.
    await tester.tap(find.text('Change the ID'));
    await tester.pumpAndSettle();
    expect(payments.saved, isEmpty);

    // Open that order: goes to the order holding the payment.
    await tester.tap(find.text('Save payment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open that order'));
    await tester.pumpAndSettle();
    expect(find.text('stub:/orders/${existing().orderId}'), findsOneWidget);
    expect(payments.saved, isEmpty);
  });

  testWidgets('edit: prefilled, delete asks twice', (tester) async {
    await pump(tester, edit: existing());
    expect(find.text('Edit payment'), findsOneWidget);
    expect(find.text('500'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Tap again to confirm'));
    await tester.pumpAndSettle();
    expect(payments.deleted, ['pay1']);
  });

  testWidgets('renders in Urdu', (tester) async {
    await pump(tester, locale: const Locale('ur'));
    expect(find.text('ادائیگی درج کریں'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
