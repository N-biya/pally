import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/features/catalog/data/product_repository.dart';

/// One catalog row: the product, its variants, and the price range shown.
typedef CatalogEntry = ({
  Product product,
  List<ProductVariant> variants,
  int minPaisa,
  int maxPaisa,
});

/// Builds entries; the price range comes from active variants when there
/// are any, else the base price.
List<CatalogEntry> catalogEntries(
  List<Product> products,
  Map<String, List<ProductVariant>> variants,
) => [
  for (final p in products)
    () {
      final vs = variants[p.id] ?? const <ProductVariant>[];
      final prices = [
        for (final v in vs)
          if (v.isActive) v.pricePaisa,
      ];
      if (prices.isEmpty) prices.add(p.basePricePaisa);
      prices.sort();
      return (
        product: p,
        variants: vs,
        minPaisa: prices.first,
        maxPaisa: prices.last,
      );
    }(),
];

/// Case-insensitive match on name, Urdu name and aliases (CAT-5 search).
bool matchesCatalogQuery(Product p, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return [
    p.name,
    ?p.nameUr,
    ...p.aliases,
  ].any((s) => s.toLowerCase().contains(q));
}

final catalogShowArchivedProvider = NotifierProvider<_Flag, bool>(_Flag.new);

class _Flag extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
}

final _productsProvider = StreamProvider<List<Product>>(
  (ref) => ref
      .watch(productRepositoryProvider)
      .watchCatalog(includeArchived: ref.watch(catalogShowArchivedProvider)),
);

final _variantsProvider = StreamProvider<Map<String, List<ProductVariant>>>(
  (ref) => ref.watch(productRepositoryProvider).watchAllVariants(),
);

/// Live catalog rows (respecting the archived filter). Combines the two
/// live queries so a change to either re-emits.
final catalogEntriesProvider = Provider<AsyncValue<List<CatalogEntry>>>((ref) {
  final products = ref.watch(_productsProvider);
  final variants = ref.watch(_variantsProvider);
  return switch ((products, variants)) {
    (AsyncData(value: final p), AsyncData(value: final v)) => AsyncData(
      catalogEntries(p, v),
    ),
    (AsyncError(:final error, :final stackTrace), _) ||
    (_, AsyncError(:final error, :final stackTrace)) => AsyncError(
      error,
      stackTrace,
    ),
    _ => const AsyncLoading(),
  };
});
