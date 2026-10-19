import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/features/catalog/application/catalog_list.dart';
import 'package:parchi/features/catalog/presentation/catalog_screen.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

Product product(
  String id,
  String name, {
  int price = 100000,
  String? ur,
  List<String> aliases = const [],
  bool active = true,
  double? capacity,
}) => Product(
  id: id,
  businessId: bizId,
  name: name,
  nameUr: ur,
  aliases: aliases,
  basePricePaisa: price,
  isActive: active,
  dailyCapacity: capacity,
  createdAt: t0,
  updatedAt: t0,
);

ProductVariant variant(String productId, int price, {bool active = true}) =>
    ProductVariant(
      id: '$productId-$price',
      businessId: bizId,
      productId: productId,
      name: 'v$price',
      pricePaisa: price,
      isActive: active,
      createdAt: t0,
      updatedAt: t0,
    );

void main() {
  group('catalogEntries', () {
    test('price range from active variants, else the base price', () {
      final entries = catalogEntries(
        [product('a', 'Cake', price: 9), product('b', 'Cookies', price: 90000)],
        {
          'a': [
            variant('a', 480000),
            variant('a', 250000),
            variant('a', 999999, active: false),
          ],
        },
      );
      expect((entries[0].minPaisa, entries[0].maxPaisa), (250000, 480000));
      expect((entries[1].minPaisa, entries[1].maxPaisa), (90000, 90000));
    });
  });

  group('matchesCatalogQuery', () {
    final p = product(
      'a',
      'Chocolate cake',
      ur: 'چاکلیٹ کیک',
      aliases: ['choc cake', 'chocolate wala'],
    );
    test('name, Urdu name and aliases, case-insensitive', () {
      expect(matchesCatalogQuery(p, ''), isTrue);
      expect(matchesCatalogQuery(p, 'CAKE'), isTrue);
      expect(matchesCatalogQuery(p, 'چاکلیٹ'), isTrue);
      expect(matchesCatalogQuery(p, 'wala'), isTrue);
      expect(matchesCatalogQuery(p, 'biryani'), isFalse);
    });
  });

  group('CatalogScreen', () {
    Future<void> pump(WidgetTester tester, List<CatalogEntry> rows) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await pumpRouted(
        tester,
        const CatalogScreen(),
        stubs: [Routes.product(Routes.newProductId), Routes.product('a')],
        overrides: [
          ...await appOverrides(),
          catalogEntriesProvider.overrideWithValue(AsyncData(rows)),
        ],
      );
    }

    final rows = catalogEntries(
      [
        product('a', 'Chocolate cake', capacity: 4),
        product('b', 'Cupcakes', price: 180000),
        product('c', 'Old item', active: false),
      ],
      {
        'a': [variant('a', 250000), variant('a', 480000)],
      },
    );

    testWidgets('empty catalog shows the empty state with an add action', (
      tester,
    ) async {
      await pump(tester, const []);
      expect(find.text('Your menu is empty'), findsOneWidget);
      await tester.tap(find.text('Add product').last);
      await tester.pumpAndSettle();
      expect(find.text('stub:/catalog/new'), findsOneWidget);
    });

    testWidgets('rows show price range, variant count, capacity, archived', (
      tester,
    ) async {
      await pump(tester, rows);
      expect(find.text('Rs 2,500–4,800'), findsOneWidget);
      expect(find.text('2 variants · 4/day'), findsOneWidget);
      expect(find.text('Rs 1,800'), findsOneWidget);
      expect(find.text('Archived'), findsOneWidget);
    });

    testWidgets('search filters and hides drag handles', (tester) async {
      await pump(tester, rows);
      expect(
        find.byIcon(PhosphorIconsRegular.dotsSixVertical),
        findsNWidgets(3),
      );
      await tester.enterText(find.byType(TextField), 'cup');
      await tester.pumpAndSettle();
      expect(find.text('Cupcakes'), findsOneWidget);
      expect(find.text('Chocolate cake'), findsNothing);
      expect(find.byIcon(PhosphorIconsRegular.dotsSixVertical), findsNothing);

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No products match your search.'), findsOneWidget);
    });

    testWidgets('tapping a product opens its editor', (tester) async {
      await pump(tester, rows);
      await tester.tap(find.text('Chocolate cake'));
      await tester.pumpAndSettle();
      expect(find.text('stub:/catalog/a'), findsOneWidget);
    });

    testWidgets('archived toggle flips the filter', (tester) async {
      await pump(tester, rows);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CatalogScreen)),
      );
      expect(container.read(catalogShowArchivedProvider), isFalse);
      await tester.tap(find.byTooltip('Show archived'));
      await tester.pump();
      expect(container.read(catalogShowArchivedProvider), isTrue);
    });
  });
}
