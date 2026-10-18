import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/catalog/data/product_repository.dart';

import '../../helpers/sample_models.dart';

void main() {
  late AppDatabase db;
  late ProductRepository repo;

  setUp(() {
    db = inMemoryDatabase();
    repo = ProductRepository(
      db,
      businessId: bizId,
      clock: () => DateTime.utc(2026, 10, 19, 9),
    );
  });
  tearDown(() => db.close());

  Product product(String id, {String name = 'Cake', int sort = 0}) => Product(
    id: id,
    businessId: bizId,
    name: name,
    basePricePaisa: 320000,
    sortOrder: sort,
    createdAt: t0,
    updatedAt: t0,
  );

  ProductVariant variant(String id, String name, int price) => ProductVariant(
    id: id,
    businessId: bizId,
    productId: 'p1',
    name: name,
    pricePaisa: price,
    createdAt: t0,
    updatedAt: t0,
  );

  Matcher problems(Set<ProductProblem> expected) => throwsA(
    isA<ProductValidationException>().having(
      (e) => e.problems,
      'problems',
      expected,
    ),
  );

  group('validation', () {
    test('name required and at most 80 chars', () {
      expect(
        () => repo.upsert(product('p', name: '  ')),
        problems({ProductProblem.nameEmpty}),
      );
      expect(
        () => repo.upsert(product('p', name: 'x' * 81)),
        problems({ProductProblem.nameTooLong}),
      );
    });

    test('prices must be ≥ 0, custom unit needs a label', () {
      expect(
        () => repo.upsert(product('p').copyWith(basePricePaisa: -1)),
        problems({ProductProblem.negativePrice}),
      );
      expect(
        () => repo.upsert(product('p').copyWith(unit: ProductUnit.custom)),
        problems({ProductProblem.customUnitNeedsLabel}),
      );
      expect(
        () => repo.saveWithVariants(product('p1'), [variant('v', '', 100)]),
        problems({ProductProblem.variantNameEmpty}),
      );
      expect(
        () => repo.saveWithVariants(product('p1'), [variant('v', '2 lb', -5)]),
        problems({ProductProblem.negativePrice}),
      );
    });

    test('names are trimmed; aliases stored as a list', () async {
      await repo.upsert(
        product('p1', name: '  Chocolate cake ').copyWith(
          aliases: ['choc cake', 'chocolate wala'],
        ),
      );
      final p = (await repo.getById('p1'))!;
      expect(p.name, 'Chocolate cake');
      expect(p.aliases, ['choc cake', 'chocolate wala']);
      final payload =
          jsonDecode((await repo.outbox.pending()).last.payloadJson)
              as Map<String, Object?>;
      expect(payload['aliases'], ['choc cake', 'chocolate wala']);
    });
  });

  group('variants', () {
    test('saved with the product, in list order', () async {
      await repo.saveWithVariants(product('p1'), [
        variant('v2', '2 lb', 480000),
        variant('v1', '1 lb', 250000),
      ]);
      final w = (await repo.withVariants('p1'))!;
      expect(w.variants.map((v) => (v.name, v.sortOrder)), [
        ('2 lb', 0),
        ('1 lb', 1),
      ]);
    });

    test('reordering and removing variants on save', () async {
      await repo.saveWithVariants(product('p1'), [
        variant('v1', '1 lb', 250000),
        variant('v2', '2 lb', 480000),
        variant('v3', '3 lb', 700000),
      ]);
      await repo.saveWithVariants(product('p1'), [
        variant('v3', '3 lb', 700000),
        variant('v1', '1 lb', 260000),
      ]);
      final w = (await repo.withVariants('p1'))!;
      expect(w.variants.map((v) => v.id), ['v3', 'v1']);
      expect(w.variants.last.pricePaisa, 260000);
      expect(await repo.variants.getById('v2'), isNull, reason: 'soft-deleted');
    });
  });

  group('catalog list', () {
    test('ordered by sort_order; archived hidden unless asked', () async {
      await repo.upsert(product('a', name: 'Brownies', sort: 2));
      await repo.upsert(product('b'));
      await repo.upsert(product('c', name: 'Cupcakes', sort: 1));
      await repo.setArchived('c', archived: true);

      expect((await repo.watchCatalog().first).map((p) => p.id), ['b', 'a']);
      expect(
        (await repo.watchCatalog(includeArchived: true).first).map((p) => p.id),
        ['b', 'c', 'a'],
      );
    });

    test('drag reorder rewrites sort_order', () async {
      for (final (i, id) in ['a', 'b', 'c'].indexed) {
        await repo.upsert(product(id, sort: i));
      }
      await repo.reorder(['c', 'a', 'b']);
      expect((await repo.watchCatalog().first).map((p) => p.id), [
        'c',
        'a',
        'b',
      ]);
      expect(await repo.nextSortOrder(), 3);
    });

    test('delete soft-deletes the product and its variants', () async {
      await repo.saveWithVariants(product('p1'), [variant('v1', '1 lb', 1)]);
      await repo.deleteProduct('p1');
      expect(await repo.getById('p1'), isNull);
      expect(await repo.variants.getById('v1'), isNull);
      final ops = (await repo.outbox.pending()).map(
        (e) => (e.targetTable, e.op),
      );
      expect(ops, contains(('products', OutboxOp.delete)));
      expect(ops, contains(('product_variants', OutboxOp.delete)));
    });

    test('variants map by product for list screens', () async {
      await repo.saveWithVariants(product('p1'), [
        variant('v1', '1 lb', 1),
        variant('v2', '2 lb', 2),
      ]);
      final map = await repo.watchAllVariants().first;
      expect(map['p1']!.map((v) => v.id), ['v1', 'v2']);
    });
  });
}
