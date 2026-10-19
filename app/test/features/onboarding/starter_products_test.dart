import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/mappers/business_mappers.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/features/catalog/data/product_repository.dart';
import 'package:parchi/features/onboarding/data/starter_products.dart';
import 'package:parchi/features/onboarding/presentation/starter_products_screen.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

class _Business extends CurrentBusiness {
  @override
  String? build() => bizId;
}

void main() {
  test('at least 8 suggestions per business type, with Urdu names', () {
    for (final type in BusinessType.values) {
      final list = starterProducts[type]!;
      expect(list.length, greaterThanOrEqualTo(8), reason: type.name);
      for (final s in list) {
        expect(s.ur, isNotEmpty);
        expect(s.pricePaisa, greaterThan(0));
        if (s.unit == ProductUnit.custom) expect(s.unitLabel, isNotNull);
      }
    }
  });

  group('StarterProductsScreen', () {
    late AppDatabase db;
    setUp(() async {
      db = inMemoryDatabase();
      await db
          .into(db.businesses)
          .insert(fullBusiness().copyWith(deletedAt: null).toRow());
    });
    tearDown(() => db.close());

    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await pumpRouted(
        tester,
        const StarterProductsScreen(),
        stubs: [Routes.onboardingLook],
        overrides: [
          ...await appOverrides(),
          appDatabaseProvider.overrideWith(() => DatabaseController(db)),
          currentBusinessIdProvider.overrideWith(_Business.new),
          businessRepositoryProvider.overrideWithValue(BusinessRepository(db)),
        ],
      );
    }

    testWidgets('shows the bakery suggestions for a bakery', (tester) async {
      await pump(tester);
      expect(find.text('Cupcakes'), findsOneWidget);
      expect(find.text('Chicken biryani'), findsNothing);
    });

    testWidgets('tap → edit price → product added', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Cupcakes'));
      await tester.pumpAndSettle();
      final price = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      );
      expect(tester.widget<TextField>(price).controller!.text, '1800');
      await tester.enterText(price, '2,000');
      await tester.tap(find.text('Add'));
      // Real DB work can't finish on the test's fake clock: let it run.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();

      final products = (await tester.runAsync(
        () => ProductRepository(db, businessId: bizId).watchCatalog().first,
      ))!;
      expect(products.single.name, 'Cupcakes');
      expect(products.single.nameUr, 'کپ کیک');
      expect(products.single.unit, ProductUnit.dozen);
      expect(products.single.basePricePaisa, 200000);
      expect(find.text('Rs 2,000'), findsOneWidget);
    });

    testWidgets('invalid price shows an error and adds nothing', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('Brownies'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        ),
        'abc',
      );
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Enter an amount like 3200'), findsOneWidget);
    });

    testWidgets('skip goes to step 3', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Skip for now'));
      await tester.pumpAndSettle();
      expect(find.text('stub:${Routes.onboardingLook}'), findsOneWidget);
    });
  });
}
