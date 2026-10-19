import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/settings/ai_settings.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/capture/application/review_seed.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/presentation/review_screen.dart';
import 'package:parchi/features/orders/application/order_form.dart';
import 'package:parchi/features/orders/application/order_form_saver.dart';
import 'package:parchi/features/orders/data/capacity_checker.dart';
import 'package:parchi/features/orders/data/order_service.dart';
import 'package:parchi/features/orders/presentation/widgets/item_picker_sheet.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';
import 'review_seed_test.dart' show catalog, result;

class _FakeDrafts extends CaptureDraftRepository {
  _FakeDrafts() : super(inMemoryDatabase());
  final calls = <String>[];

  @override
  Future<void> setStatus(
    String id,
    CaptureDraftStatus status, {
    String? parseResultJson,
    String? error,
  }) async => calls.add('status ${status.name}');

  @override
  Future<void> close(String id, CaptureDraftStatus status) async =>
      calls.add('close ${status.name}');
}

class _FakeSaver extends OrderFormSaver {
  _FakeSaver()
    : super(
        service: OrderService(db: inMemoryDatabase(), businessId: bizId),
        customers: CustomerRepository(inMemoryDatabase(), businessId: bizId),
        addresses: CustomerAddressRepository(
          inMemoryDatabase(),
          businessId: bizId,
        ),
      );

  OrderForm? form;
  OrderSource? source;
  String? parseJobId;
  String? rawMessage;

  @override
  Future<Order> save(
    OrderForm form, {
    OrderSource source = OrderSource.manual,
    String? rawMessage,
    String? parseJobId,
  }) async {
    this.form = form;
    this.source = source;
    this.parseJobId = parseJobId;
    this.rawMessage = rawMessage;
    return minimalOrder().copyWith(id: 'o9', orderNumber: 1009);
  }
}

class _NoCapacity extends CapacityChecker {
  _NoCapacity() : super(inMemoryDatabase(), businessId: bizId);
  @override
  Future<List<CapacityWarning>> check(
    DateTime? day,
    List<CapacityLine> lines, {
    String? excludeOrderId,
  }) async => const [];
}

CaptureDraftRow row(
  CaptureDraftStatus status, {
  String body = 'Ayesha: 2 pound cake kal 4 baje, red velvet slice bhi',
  String? error,
}) => CaptureDraftRow(
  id: 'd1',
  inputType: CaptureInputType.text,
  body: body,
  status: status,
  error: error,
  parseResultJson: status == CaptureDraftStatus.readyForReview ? '{}' : null,
  createdAt: t0,
);

void main() {
  late _FakeDrafts drafts;
  late _FakeSaver saver;

  Future<void> pump(
    WidgetTester tester,
    CaptureDraftRow draft, {
    ReviewSeed? seed,
    bool ai = true,
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    drafts = _FakeDrafts();
    saver = _FakeSaver();
    final overrides = <Override>[
      ...await appOverrides(prefs: {AiReadingEnabled.key: ai}),
      captureDraftProvider('d1').overrideWith((ref) => Stream.value(draft)),
      reviewSeedProvider('d1').overrideWith((ref) async => seed),
      captureDraftRepositoryProvider.overrideWithValue(drafts),
      orderFormSaverProvider.overrideWithValue(saver),
      capacityCheckerProvider.overrideWithValue(_NoCapacity()),
      currentBusinessProvider.overrideWith(
        (ref) => Stream.value(fullBusiness().copyWith(deletedAt: null)),
      ),
      orderableCatalogProvider.overrideWithValue(catalog),
      customerRepositoryProvider.overrideWithValue(
        CustomerRepository(inMemoryDatabase(), businessId: bizId),
      ),
      contactLauncherProvider.overrideWithValue(
        ContactLauncher(open: (_) async => true),
      ),
    ];
    await pumpRouted(
      tester,
      const ReviewScreen(draftId: 'd1'),
      overrides: overrides,
      stubs: ['/orders/:id', '/today'],
      pushed: true,
      locale: locale,
      // The reading state animates until the result arrives.
      settle: draft.status != CaptureDraftStatus.parsing,
    );
  }

  Future<ReviewSeed> seedFor(Map<String, Object?> r) async => seedFromResult(
    result: r,
    rawText: row(CaptureDraftStatus.readyForReview).body!,
    catalog: catalog,
    customers: CustomerRepository(inMemoryDatabase(), businessId: bizId),
    business: fullBusiness(),
  );

  testWidgets('reading: skeleton, and fill manually is always there', (
    tester,
  ) async {
    await pump(tester, row(CaptureDraftStatus.parsing));
    expect(find.text('Reading the order…'), findsOneWidget);
    await tester.tap(find.text('Fill manually instead'));
    await tester.pumpAndSettle();
    expect(find.text('Save order'), findsOneWidget);
    expect(find.text('Reading the order…'), findsNothing);
    expect(find.text('Original message'), findsOneWidget);
  });

  testWidgets('queued offline', (tester) async {
    await pump(tester, row(CaptureDraftStatus.queued));
    expect(find.text("We'll read it when you're back online."), findsOne);
  });

  testWidgets('failed (quota): message, try again', (tester) async {
    await pump(
      tester,
      row(CaptureDraftStatus.failed, error: 'quota_exceeded'),
    );
    expect(find.textContaining('Daily AI limit reached'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(drafts.calls, ['status queued']);
  });

  testWidgets('not an order: create anyway opens the form', (tester) async {
    final seed = await tester.runAsync(
      () => seedFor({...result(), 'isOrder': false, 'items': <Object>[]}),
    );
    await pump(tester, row(CaptureDraftStatus.readyForReview), seed: seed);
    expect(find.text('This looks like a question, not an order.'), findsOne);
    await tester.tap(find.text('Create order anyway'));
    await tester.pumpAndSettle();
    expect(find.text('Save order'), findsOneWidget);
  });

  testWidgets('ready: highlights, unmatched item, save closes the draft', (
    tester,
  ) async {
    final seed = await tester.runAsync(
      () => seedFor(
        result(
          items: [
            {
              'rawText': '2 pound cake',
              'productId': 'cake',
              'variantId': 'cake-2lb',
              'quantity': 1,
              'confidence': 'high',
            },
            {
              'rawText': 'red velvet slice',
              'productId': null,
              'variantId': null,
              'name': 'Red velvet slice',
              'quantity': 1,
              'confidence': 'low',
            },
          ],
        ),
      ),
    );
    await pump(tester, row(CaptureDraftStatus.readyForReview), seed: seed);
    expect(find.text('Chocolate cake (2 lb)'), findsOneWidget);
    expect(find.text('"red velvet slice" isn\'t in your menu'), findsOneWidget);
    expect(find.text('Check'), findsWidgets); // time is medium confidence
    expect(find.textContaining('Advance mentioned (JazzCash)'), findsOneWidget);

    await tester.tap(find.text('Add as custom'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(ItemPickerSheet),
            matching: find.byType(TextField),
          )
          .at(1),
      '400',
    );
    await tester.tap(find.textContaining('Add to order'));
    await tester.pumpAndSettle();
    expect(find.textContaining("isn't in your menu"), findsNothing);

    await tester.tap(find.text('Save order'));
    await tester.pumpAndSettle();
    expect(saver.form!.lines, hasLength(2));
    expect(saver.source, OrderSource.whatsappText);
    expect(saver.parseJobId, 'd1');
    expect(saver.rawMessage, startsWith('Ayesha:'));
    expect(drafts.calls, ['close saved']);
    expect(find.text('stub:/orders/o9'), findsOneWidget);
  });

  testWidgets('no item matched: adding one keeps the screen working', (
    tester,
  ) async {
    final seed = await tester.runAsync(
      () => seedFor(
        result(
          items: [
            {
              'rawText': '1 small item',
              'productId': null,
              'variantId': null,
              'name': 'Small item',
              'quantity': 1,
              'confidence': 'low',
            },
          ],
        ),
      ),
    );
    await pump(tester, row(CaptureDraftStatus.readyForReview), seed: seed);
    await tester.tap(find.text('Add as custom'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(ItemPickerSheet),
            matching: find.byType(TextField),
          )
          .at(1),
      '500',
    );
    await tester.tap(find.textContaining('Add to order'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Small item'), findsOneWidget);
  });

  testWidgets('missing info is flagged until filled', (tester) async {
    final seed = await tester.runAsync(
      () => seedFor(
        result(
          delivery: {
            'type': 'delivery',
            'date': null,
            'windowStart': null,
            'windowEnd': null,
            'addressText': null,
          },
        ),
      ),
    );
    await pump(tester, row(CaptureDraftStatus.readyForReview), seed: seed);
    expect(
      find.text('Missing info: delivery date, delivery time, address'),
      findsOneWidget,
    );
    expect(find.text('Missing'), findsWidgets);
  });

  testWidgets('filling every missing field on a phone screen, then save', (
    tester,
  ) async {
    final seed = await tester.runAsync(
      () => seedFor(
        result(
          delivery: {
            'type': 'delivery',
            'date': null,
            'windowStart': null,
            'windowEnd': null,
            'addressText': null,
          },
        ),
      ),
    );
    await pump(tester, row(CaptureDraftStatus.readyForReview), seed: seed);
    tester.view.physicalSize = const Size(720, 1650);
    tester.view.devicePixelRatio = 2;
    await tester.pumpAndSettle();

    Future<void> reveal(Finder f) async {
      await tester.dragUntilVisible(
        f,
        find.byType(ListView).first,
        const Offset(0, -150),
      );
      await tester.pumpAndSettle();
    }

    await reveal(find.text('Pick a date'));
    await tester.tap(find.text('Pick a date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await reveal(find.text('Other time'));
    await tester.tap(find.text('Other time'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await reveal(find.text('Address'));
    await tester.enterText(
      find.descendant(
        of: find.byType(ParchiInput).last,
        matching: find.byType(TextField),
      ),
      'House 12, DHA',
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Save order'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('stub:/orders/o9'), findsOneWidget);
  });

  testWidgets('AI reading off: straight to the manual form', (tester) async {
    await pump(tester, row(CaptureDraftStatus.queued), ai: false);
    expect(find.text('Save order'), findsOneWidget);
    expect(find.text('Original message'), findsOneWidget);
  });

  testWidgets('discard asks twice, then closes the draft', (tester) async {
    await pump(tester, row(CaptureDraftStatus.queued));
    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Discard'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Tap again to confirm'));
    await tester.pumpAndSettle();
    expect(drafts.calls, ['close discarded']);
    expect(find.text('stub:home'), findsOneWidget);
  });

  testWidgets('renders in Urdu', (tester) async {
    await pump(
      tester,
      row(CaptureDraftStatus.queued),
      locale: const Locale('ur'),
    );
    expect(tester.takeException(), isNull);
  });
}
