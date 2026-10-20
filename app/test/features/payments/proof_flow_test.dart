import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/payments/application/payment_form.dart';
import 'package:parchi/features/payments/application/proof_suggestions.dart';
import 'package:parchi/features/payments/data/payment_text_reader.dart';
import 'package:parchi/features/payments/data/proof_images.dart';
import 'package:parchi/features/payments/presentation/proof_order_chooser.dart';
import 'package:parchi/features/payments/presentation/record_payment_screen.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';
import 'ocr_fixtures.dart';

class _FakeImages extends ProofImages {
  final calls = <String>[];
  @override
  Future<String?> pick({required bool camera}) async {
    calls.add(camera ? 'camera' : 'gallery');
    return '/data/proofs/p1.jpg';
  }

  @override
  Future<String?> store(String source) async {
    calls.add('store $source');
    return '/data/proofs/shared.jpg';
  }

  @override
  Future<void> discard(String path) async => calls.add('discard $path');
}

class _FakePayments extends PaymentRepository {
  _FakePayments() : super(inMemoryDatabase(), businessId: bizId);
  final saved = <Payment>[];
  @override
  Future<Payment> upsert(Payment model) async {
    saved.add(model);
    return model;
  }

  @override
  Future<Payment?> findByTransactionRef(
    String ref, {
    String? excludeId,
  }) async => null;
}

final Order order = minimalOrder().copyWith(
  id: 'o1',
  orderNumber: 1024,
  totalPaisa: 500000,
);

OrderEntry entry(
  String id, {
  String name = 'Someone',
  int total = 100000,
  int paid = 0,
  int daysAway = 0,
  OrderStatus status = OrderStatus.confirmed,
}) => (
  view: (
    order: minimalOrder().copyWith(
      id: id,
      orderNumber: 1000 + id.hashCode % 100,
      totalPaisa: total,
      status: status,
      deliveryDate: DateTime.utc(2026, 10, 20).add(Duration(days: daysAway)),
    ),
    items: const [],
    paidPaisa: paid,
  ),
  customer: Customer(
    id: 'c$id',
    businessId: bizId,
    name: name,
    createdAt: t0,
    updatedAt: t0,
  ),
);

void main() {
  group('which order (suggestions)', () {
    final now = DateTime.utc(2026, 10, 20, 7);

    test('open balances only; name match, then amount, then nearest', () {
      final all = [
        entry('far', daysAway: 9),
        entry('near', daysAway: 1),
        entry('paid', paid: 100000),
        entry('cancelled', status: OrderStatus.cancelled),
        entry('amount', total: 200000, daysAway: 5),
        entry('named', name: 'Ayesha Khan', daysAway: 7),
      ];
      final ids = suggestOrdersForProof(
        all,
        ocrText: 'JazzCash\nMoney Sent to AYESHA K\nRs. 2,000',
        now: now,
        amountPaisa: 200000,
      ).map((e) => e.order.id);
      expect(ids, ['named', 'amount', 'near', 'far']);
    });
  });

  late _FakeImages images;
  late _FakePayments payments;

  Future<void> pump(WidgetTester tester, {String? shared}) async {
    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    images = _FakeImages();
    payments = _FakePayments();
    await pumpRouted(
      tester,
      RecordPaymentScreen(orderId: 'o1', draftImage: shared),
      pushed: true,
      overrides: [
        ...await appOverrides(),
        paymentSeedProvider.overrideWith(
          (ref, key) async => (order: order, paidPaisa: 0, existing: null),
        ),
        paymentRepositoryProvider.overrideWithValue(payments),
        proofImagesProvider.overrideWithValue(images),
        paymentTextReaderProvider.overrideWithValue(
          (path) async => ocrFixtures.first.text,
        ),
      ],
    );
  }

  testWidgets('add screenshot: read, fill, highlight, save with proof', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Add screenshot'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();
    expect(images.calls, ['gallery']);
    expect(
      find.text('Detected: JazzCash · Rs 2,000 · TID 51234567890'),
      findsOneWidget,
    );
    expect(find.text('2000'), findsOneWidget);
    expect(find.text('51234567890'), findsOneWidget);
    await tester.tap(find.text('Save payment'));
    await tester.pumpAndSettle();
    final p = payments.saved.single;
    expect(p.amountPaisa, 200000);
    expect(p.method, PaymentMethod.jazzcash);
    expect(p.transactionRef, '51234567890');
    expect(p.proofPath, '/data/proofs/p1.jpg');
    expect(p.ocrText, contains('JazzCash'));
  });

  testWidgets('remove screenshot deletes the stored copy', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Add screenshot'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove screenshot'));
    await tester.pumpAndSettle();
    expect(images.calls, ['camera', 'discard /data/proofs/p1.jpg']);
    expect(find.text('Add screenshot'), findsOneWidget);
  });

  testWidgets('a shared screenshot is stored, read, and the share dropped', (
    tester,
  ) async {
    await pump(tester, shared: '/cache/capture/s.jpg');
    await tester.pumpAndSettle();
    expect(images.calls, [
      'store /cache/capture/s.jpg',
      'discard /cache/capture/s.jpg',
    ]);
    expect(find.textContaining('Detected: JazzCash'), findsOneWidget);
  });

  testWidgets('shared without an order: choose it first', (tester) async {
    await pumpRouted(
      tester,
      const ProofOrderChooser(image: '/cache/capture/s.jpg'),
      stubs: ['/payments/new'],
      overrides: [
        ...await appOverrides(),
        sharedProofTextProvider.overrideWith(
          (ref, path) async => 'easypaisa\nRs 1,000\nfrom Sana R',
        ),
        orderEntriesProvider.overrideWithValue(
          AsyncData([
            entry('o7', name: 'Sana Riaz'),
            entry('o8', paid: 100000),
          ]),
        ),
      ],
    );
    expect(find.text('Which order is this for?'), findsOneWidget);
    expect(find.text('Sana Riaz'), findsOneWidget);
    expect(find.text('Someone'), findsNothing); // fully paid
    await tester.tap(find.text('Sana Riaz'));
    await tester.pumpAndSettle();
    expect(find.textContaining('stub:/payments/new'), findsOneWidget);
  });
}
