import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/l10n/generated/app_localizations_en.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/catalog/application/product_form.dart';
import 'package:parchi/features/catalog/data/product_photos.dart';
import 'package:parchi/features/catalog/data/product_repository.dart';
import 'package:parchi/features/catalog/presentation/product_editor_screen.dart';
import 'package:parchi/features/catalog/presentation/widgets/variant_rows.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

/// Records writes; never touches a database.
class _FakeRepo extends ProductRepository {
  _FakeRepo() : super(inMemoryDatabase(), businessId: bizId);

  (Product, List<ProductVariant>)? saved;
  String? deleted;

  @override
  Future<Product> saveWithVariants(Product p, List<ProductVariant> v) async {
    saved = (p, v);
    return p;
  }

  @override
  Future<int> nextSortOrder() async => 7;

  @override
  Future<void> deleteProduct(String id) async => deleted = id;
}

class _FakePhotos implements ProductPhotos {
  @override
  Future<String?> pick(String productId) async => '/photos/$productId.jpg';
  @override
  Future<void> delete(String path) async {}
  @override
  Future<String?> upload(String b, String p, String path) async => null;
}

ProductWithVariants existing() => (
  product: Product(
    id: 'p1',
    businessId: bizId,
    name: 'Chocolate cake',
    nameUr: 'چاکلیٹ کیک',
    basePricePaisa: 320000,
    aliases: const ['choc cake'],
    dailyCapacity: 4,
    sortOrder: 2,
    createdAt: t0,
    updatedAt: t0,
  ),
  variants: [
    ProductVariant(
      id: 'v1',
      businessId: bizId,
      productId: 'p1',
      name: '2 lb',
      pricePaisa: 480000,
      createdAt: t0,
      updatedAt: t0,
    ),
  ],
);

void main() {
  final l10n = AppLocalizationsEn();

  group('ProductForm', () {
    test('validation messages', () {
      final f = ProductForm(null)
        ..unit = ProductUnit.custom
        ..addVariant();
      f.price.text = 'abc';
      f.capacity.text = '-2';
      expect(f.validate(l10n), isFalse);
      expect(f.nameError, 'Enter a name');
      expect(f.unitLabelError, 'Enter the unit name');
      expect(f.priceError, 'Enter an amount like 3200');
      expect(f.capacityError, isNotNull);
      expect(f.variants.single.nameError, 'Name each variant');
      expect(f.variants.single.priceError, isNotNull);
    });

    test('builds trimmed models; unit label only for custom units', () {
      final f = ProductForm(null);
      f.name.text = '  Biryani ';
      f.price.text = '18,000';
      f.unitLabel.text = 'deg';
      f.capacity.text = '2.5';
      expect(f.validate(l10n), isTrue);
      final (p, vs) = f.build(businessId: bizId, now: t1, sortOrder: 3);
      expect(p.name, 'Biryani');
      expect(p.basePricePaisa, 1800000);
      expect(p.unitLabel, isNull);
      expect(p.dailyCapacity, 2.5);
      expect(p.sortOrder, 3);
      expect(vs, isEmpty);
    });

    test('editing keeps id, created time and sort order', () {
      final f = ProductForm(existing());
      expect(f.name.text, 'Chocolate cake');
      expect(f.price.text, '3200');
      expect(f.capacity.text, '4');
      expect(f.variants.single.price.text, '4800');
      f.price.text = '3500';
      expect(f.validate(l10n), isTrue);
      final (p, vs) = f.build(businessId: bizId, now: t1, sortOrder: 99);
      expect((p.id, p.createdAt, p.sortOrder), ('p1', t0, 2));
      expect(p.basePricePaisa, 350000);
      expect(vs.single.id, 'v1');
    });
  });

  group('ProductEditorScreen', () {
    late _FakeRepo repo;

    Future<void> pump(WidgetTester tester, ProductWithVariants? data) async {
      // Tall enough that every field of the long form is built.
      tester.view.physicalSize = const Size(1080, 7000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      repo = _FakeRepo();
      await pumpRouted(
        tester,
        ProductEditorScreen(productId: data?.product.id ?? 'new'),
        pushed: true,
        overrides: [
          ...await appOverrides(),
          productRepositoryProvider.overrideWithValue(repo),
          productPhotosProvider.overrideWithValue(_FakePhotos()),
          productForEditProvider.overrideWith((ref, id) async => data),
        ],
      );
    }

    Finder input(String label) => find.descendant(
      of: find
          .ancestor(of: find.text(label), matching: find.byType(Column))
          .first,
      matching: find.byType(TextField),
    );

    Future<void> tapText(WidgetTester tester, String text) async {
      await tester.ensureVisible(find.text(text).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    testWidgets('new product: inline errors, then saves everything', (
      tester,
    ) async {
      await pump(tester, null);
      expect(find.text('New product'), findsOneWidget);
      await tapText(tester, 'Save');
      expect(find.text('Enter a name'), findsOneWidget);
      expect(repo.saved, isNull);

      await tester.enterText(input('Name'), 'Cupcakes');
      await tester.enterText(input('Price'), '1,800');
      await tapText(tester, 'Dozen');
      await tapText(tester, 'Add variant');
      final variantFields = find.descendant(
        of: find.byType(VariantRows),
        matching: find.byType(TextField),
      );
      await tester.enterText(variantFields.at(0), 'Box of 6');
      await tester.enterText(variantFields.at(1), '950');
      await tester.enterText(input('Customers also call it'), 'cup cake,');
      await tester.pumpAndSettle();
      await tapText(tester, 'Add photo');
      await tapText(tester, 'Save');

      final (p, vs) = repo.saved!;
      expect(p.name, 'Cupcakes');
      expect(p.unit, ProductUnit.dozen);
      expect(p.basePricePaisa, 180000);
      expect(p.aliases, ['cup cake']);
      expect(p.sortOrder, 7);
      expect(p.imagePath, endsWith('.jpg'));
      expect((vs.single.name, vs.single.pricePaisa), ('Box of 6', 95000));
    });

    testWidgets('existing product loads its values', (tester) async {
      await pump(tester, existing());
      expect(find.text('Edit product'), findsOneWidget);
      expect(find.text('Chocolate cake'), findsOneWidget);
      expect(find.text('2 lb'), findsOneWidget);
      expect(find.widgetWithText(InputChip, 'choc cake'), findsOneWidget);
    });

    testWidgets('delete asks twice, then deletes', (tester) async {
      await pump(tester, existing());
      await tester.tap(find.byTooltip('Delete product'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(repo.deleted, isNull);
      await tester.tap(find.text('Tap again to confirm'));
      await tester.pumpAndSettle();
      expect(repo.deleted, 'p1');
      expect(find.text('stub:home'), findsOneWidget);
    });

    testWidgets('removing a variant drops it from the save', (tester) async {
      await pump(tester, existing());
      await tester.ensureVisible(find.byTooltip('Remove variant'));
      await tester.tap(find.byTooltip('Remove variant'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Save');
      expect(repo.saved!.$2, isEmpty);
    });
  });
}
