import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/data/synced_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/mappers/catalog_mappers.dart';
import 'package:parchi/core/db/tables/synced_tables.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/core/models/enums.dart';

/// Why a product can't be saved (shown inline in the editor).
enum ProductProblem {
  nameEmpty,
  nameTooLong,
  negativePrice,
  customUnitNeedsLabel,
  variantNameEmpty,
}

class ProductValidationException implements Exception {
  const ProductValidationException(this.problems);
  final Set<ProductProblem> problems;
}

/// A product with its variants in display order.
typedef ProductWithVariants = ({
  Product product,
  List<ProductVariant> variants,
});

abstract final class ProductRules {
  static const maxName = 80;

  static Set<ProductProblem> check(
    Product p, [
    List<ProductVariant> variants = const [],
  ]) => {
    if (p.name.trim().isEmpty) ProductProblem.nameEmpty,
    if (p.name.trim().length > maxName) ProductProblem.nameTooLong,
    if (p.basePricePaisa < 0 || variants.any((v) => v.pricePaisa < 0))
      ProductProblem.negativePrice,
    if (p.unit == ProductUnit.custom && (p.unitLabel?.trim() ?? '').isEmpty)
      ProductProblem.customUnitNeedsLabel,
    if (variants.any((v) => v.name.trim().isEmpty))
      ProductProblem.variantNameEmpty,
  };
}

/// Variants (CAT-01): always read in `sort_order`.
class ProductVariantRepository
    extends
        SyncedRepository<ProductVariants, ProductVariantRow, ProductVariant> {
  ProductVariantRepository(super.db, {required super.businessId, super.clock});

  @override
  $ProductVariantsTable get table => db.productVariants;
  @override
  ProductVariantRow toRow(ProductVariant model) => model.toRow();
  @override
  ProductVariant toDomain(ProductVariantRow row) => row.toDomain();
  @override
  Map<String, Object?> toWire(ProductVariant model) => model.toWire();
  @override
  ProductVariant stamp(
    ProductVariant model, {
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) => model.copyWith(updatedAt: updatedAt, deletedAt: deletedAt);

  Future<List<ProductVariant>> forProduct(String productId) async =>
      (await (live()
                ..where((v) => v.productId.equals(productId))
                ..orderBy([(v) => OrderingTerm.asc(v.sortOrder)]))
              .get())
          .map(toDomain)
          .toList();
}

/// Products (CAT-01): validated writes, ordered list, archive, and
/// product + variants saved together.
class ProductRepository
    extends SyncedRepository<Products, ProductRow, Product> {
  ProductRepository(
    super.db, {
    required super.businessId,
    super.clock,
    ProductVariantRepository? variants,
  }) : variants =
           variants ??
           ProductVariantRepository(db, businessId: businessId, clock: clock);

  final ProductVariantRepository variants;

  @override
  $ProductsTable get table => db.products;
  @override
  ProductRow toRow(Product model) => model.toRow();
  @override
  Product toDomain(ProductRow row) => row.toDomain();
  @override
  Map<String, Object?> toWire(Product model) => model.toWire();
  @override
  Product stamp(
    Product model, {
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) => model.copyWith(updatedAt: updatedAt, deletedAt: deletedAt);

  @override
  Future<Product> upsert(Product model) {
    final problems = ProductRules.check(model);
    if (problems.isNotEmpty) throw ProductValidationException(problems);
    return super.upsert(model.copyWith(name: model.name.trim()));
  }

  /// Saves the product and its variants in one transaction. Variants not in
  /// [variantList] are soft-deleted; list order becomes `sort_order`.
  Future<Product> saveWithVariants(
    Product product,
    List<ProductVariant> variantList,
  ) {
    final problems = ProductRules.check(product, variantList);
    if (problems.isNotEmpty) throw ProductValidationException(problems);
    return db.transaction(() async {
      final saved = await upsert(product);
      final keep = {for (final v in variantList) v.id};
      for (final old in await variants.forProduct(saved.id)) {
        if (!keep.contains(old.id)) await variants.softDelete(old.id);
      }
      for (var i = 0; i < variantList.length; i++) {
        await variants.upsert(
          variantList[i].copyWith(
            productId: saved.id,
            name: variantList[i].name.trim(),
            sortOrder: i,
          ),
        );
      }
      return saved;
    });
  }

  Future<ProductWithVariants?> withVariants(String id) async {
    final product = await getById(id);
    if (product == null) return null;
    return (product: product, variants: await variants.forProduct(id));
  }

  /// Catalog list in the seller's order; archived (inactive) hidden unless
  /// [includeArchived].
  Stream<List<Product>> watchCatalog({bool includeArchived = false}) {
    final q = live()
      ..orderBy([
        (p) => OrderingTerm.asc(p.sortOrder),
        (p) => OrderingTerm.asc(p.name),
      ]);
    if (!includeArchived) q.where((p) => p.isActive.equals(true));
    return q.watch().map((rows) => rows.map(toDomain).toList());
  }

  /// Variants of every live product, keyed by product id (list screens).
  Stream<Map<String, List<ProductVariant>>> watchAllVariants() =>
      (variants.live()..orderBy([(v) => OrderingTerm.asc(v.sortOrder)]))
          .watch()
          .map((rows) {
            final byProduct = <String, List<ProductVariant>>{};
            for (final r in rows) {
              (byProduct[r.productId] ??= []).add(variants.toDomain(r));
            }
            return byProduct;
          });

  /// Applies a drag-reorder: [orderedIds] become sort_order 0..n.
  Future<void> reorder(List<String> orderedIds) => db.transaction(() async {
    for (var i = 0; i < orderedIds.length; i++) {
      final p = await getById(orderedIds[i]);
      if (p != null && p.sortOrder != i) await upsert(p.copyWith(sortOrder: i));
    }
  });

  Future<void> setArchived(String id, {required bool archived}) async {
    final p = await getById(id);
    if (p != null) await upsert(p.copyWith(isActive: !archived));
  }

  /// Soft-deletes the product and its variants.
  Future<void> deleteProduct(String id) => db.transaction(() async {
    for (final v in await variants.forProduct(id)) {
      await variants.softDelete(v.id);
    }
    await softDelete(id);
  });

  /// Next sort position (new products go last).
  Future<int> nextSortOrder() async {
    final max = table.sortOrder.max();
    final row =
        await (db.selectOnly(table)
              ..addColumns([max])
              ..where(
                table.deletedAt.isNull() & table.businessId.equals(businessId),
              ))
            .getSingle();
    return (row.read(max) ?? -1) + 1;
  }
}

final productRepositoryProvider = Provider<ProductRepository>(
  (ref) => ProductRepository(
    ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
  ),
);
