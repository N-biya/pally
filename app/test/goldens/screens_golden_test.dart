@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/sync/sync_status.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/core/widgets/sync_dot.dart';
import 'package:parchi/features/capture/application/review_seed.dart';
import 'package:parchi/features/capture/presentation/review_screen.dart';
import 'package:parchi/features/delivery/presentation/delivery_list_screen.dart';
import 'package:parchi/features/orders/application/order_detail.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/data/capacity_checker.dart';
import 'package:parchi/features/orders/presentation/order_detail_screen.dart';
import 'package:parchi/features/orders/presentation/widgets/item_picker_sheet.dart';
import 'package:parchi/features/prep/application/prep_list.dart';
import 'package:parchi/features/prep/data/prep_checks_repository.dart';
import 'package:parchi/features/prep/domain/prep_aggregation.dart';
import 'package:parchi/features/prep/presentation/prep_list_screen.dart';
import 'package:parchi/features/today/application/today.dart';
import 'package:parchi/features/today/presentation/today_screen.dart';

import '../features/capture/review_screen_test.dart' show row;
import '../features/capture/review_seed_test.dart' show catalog, result;
import '../features/delivery/delivery_list_test.dart' show entry;
import '../features/orders/orders_feed_test.dart' show ayesha, order, pay;
import '../features/prep/prep_list_screen_test.dart' show line;
import '../helpers/app_overrides.dart';
import '../helpers/fonts.dart';
import '../helpers/pump_widget.dart';
import '../helpers/sample_models.dart';

/// QA-01 (FE §6, §10): key screens in light LTR, dark LTR and light RTL
/// (Urdu), plus Review at text scale 1.8. Update with
/// `./tool/dev.ps1 goldens`.
typedef _Variant = ({String name, Brightness brightness, Locale locale});

const List<_Variant> _variants = [
  (name: 'light_ltr', brightness: Brightness.light, locale: Locale('en')),
  (name: 'dark_ltr', brightness: Brightness.dark, locale: Locale('en')),
  (name: 'light_rtl', brightness: Brightness.light, locale: Locale('ur')),
];

class _NoCapacity extends CapacityChecker {
  _NoCapacity() : super(inMemoryDatabase(), businessId: bizId);
  @override
  Future<List<CapacityWarning>> check(
    DateTime? day,
    List<CapacityLine> lines, {
    String? excludeOrderId,
  }) async => const [];
}

void main() {
  setUpAll(loadAppFonts);

  // Monday 19 Oct 2026, 10:00 in Karachi; deliveries on Tuesday.
  final now = DateTime.utc(2026, 10, 19, 5);
  final today = DateTime.utc(2026, 10, 19);
  final tuesday = DateTime.utc(2026, 10, 20);
  final business = fullBusiness().copyWith(deletedAt: null);

  /// A 412×915 phone; the golden is the whole app window.
  Future<void> shoot(
    WidgetTester tester,
    String file,
    Widget screen,
    List<Override> overrides,
    _Variant v, {
    bool pushed = false,
    List<String> stubs = const [],
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await pumpRouted(
      tester,
      screen,
      overrides: overrides,
      locale: v.locale,
      brightness: v.brightness,
      textScale: textScale,
      pushed: pushed,
      stubs: stubs,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/screens/$file.png'),
    );
  }

  for (final v in _variants) {
    testWidgets('today ${v.name}', (tester) async {
      final entries = joinOrders(
        [
          order('m', 1001, day: today, window: 600, customerId: 'c1'),
          order('a', 1002, day: today, window: 840, total: 200000),
          order('p', 1003, day: today, type: DeliveryType.pickup),
          order('late', 1006, day: DateTime.utc(2026, 10, 18)),
        ],
        const [],
        [pay('m', 100000)],
        [ayesha],
      );
      await shoot(
        tester,
        'today_${v.name}',
        TodayScreen(now: now),
        [
          orderEntriesProvider.overrideWithValue(AsyncData(entries)),
          currentBusinessProvider.overrideWith((ref) => Stream.value(business)),
          waitingDraftsProvider.overrideWith((ref) => Stream.value(2)),
          syncStateProvider.overrideWithValue(const SyncPending(3)),
        ],
        v,
      );
    });

    testWidgets('order detail ${v.name}', (tester) async {
      final o = minimalOrder().copyWith(
        id: 'o1',
        orderNumber: 1024,
        customerId: 'c1',
        status: OrderStatus.confirmed,
        deliveryDate: tuesday,
        windowStart: 16 * 60,
        windowEnd: 18 * 60,
        addressText: 'House 12, DHA',
        subtotalPaisa: 320000,
        deliveryChargePaisa: 20000,
        discountPaisa: 10000,
        totalPaisa: 330000,
      );
      final payments = [pay('o1', 100000)];
      final entries = joinOrders(
        [o],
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
      await shoot(
        tester,
        'order_detail_${v.name}',
        OrderDetailScreen(orderId: 'o1', now: now),
        [
          orderEntriesProvider.overrideWithValue(AsyncData(entries)),
          orderPaymentsProvider(
            'o1',
          ).overrideWith((ref) => Stream.value(payments)),
        ],
        v,
      );
    });

    testWidgets('prep list ${v.name}', (tester) async {
      final groups = <PrepGroup>[
        (
          start: null,
          end: null,
          anyTime: false,
          lines: [
            line(
              'cake:2lb',
              'Chocolate cake',
              7,
              variant: '2 lb',
              fromNew: true,
              notes: [(orderNumber: 1024, note: 'Happy Birthday Ali')],
            ),
            line('cupcakes:', 'Cupcakes', 60),
          ],
        ),
      ];
      await shoot(
        tester,
        'prep_list_${v.name}',
        PrepListScreen(day: tuesday, now: now),
        [
          ...await appOverrides(),
          prepListProvider.overrideWith((ref, q) => AsyncData(groups)),
          prepChecksProvider.overrideWith(
            (ref, d) => Stream.value({'cupcakes:'}),
          ),
        ],
        v,
        pushed: true,
      );
    });

    testWidgets('delivery list ${v.name}', (tester) async {
      await shoot(
        tester,
        'delivery_list_${v.name}',
        DeliveryListScreen(day: tuesday, now: now),
        [
          ...await appOverrides(),
          orderEntriesProvider.overrideWithValue(
            AsyncData([
              entry(1024, start: 600, end: 720, paid: 20000),
              entry(1025, start: 960, end: 1080, total: 250000),
              entry(1026),
              entry(1027, type: DeliveryType.pickup),
            ]),
          ),
          contactLauncherProvider.overrideWithValue(
            ContactLauncher(open: (_) async => true),
          ),
        ],
        v,
        pushed: true,
      );
    });
  }

  Future<void> review(WidgetTester tester, _Variant v, double scale) async {
    final seed = await tester.runAsync(
      () => seedFromResult(
        result: result(),
        rawText: row(CaptureDraftStatus.readyForReview).body!,
        catalog: catalog,
        customers: CustomerRepository(inMemoryDatabase(), businessId: bizId),
        business: fullBusiness(),
      ),
    );
    final scaleName = scale == 1
        ? ''
        : '_x${scale.toString().replaceAll('.', '')}';
    await shoot(
      tester,
      'review_${v.name}$scaleName',
      const ReviewScreen(draftId: 'd1'),
      [
        ...await appOverrides(),
        captureDraftProvider('d1').overrideWith(
          (ref) => Stream.value(row(CaptureDraftStatus.readyForReview)),
        ),
        reviewSeedProvider('d1').overrideWith((ref) async => seed),
        capacityCheckerProvider.overrideWithValue(_NoCapacity()),
        currentBusinessProvider.overrideWith((ref) => Stream.value(business)),
        orderableCatalogProvider.overrideWithValue(catalog),
        customerRepositoryProvider.overrideWithValue(
          CustomerRepository(inMemoryDatabase(), businessId: bizId),
        ),
        contactLauncherProvider.overrideWithValue(
          ContactLauncher(open: (_) async => true),
        ),
      ],
      v,
      pushed: true,
      textScale: scale,
    );
  }

  for (final v in _variants) {
    testWidgets('review ${v.name}', (tester) => review(tester, v, 1));
  }
  testWidgets('review light_ltr text 1.8', (tester) async {
    await review(tester, _variants.first, 1.8);
  });
}
