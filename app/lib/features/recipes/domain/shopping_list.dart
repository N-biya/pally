import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/recipe.dart';
import 'package:parchi/features/prep/domain/prep_aggregation.dart';
import 'package:parchi/features/recipes/domain/units.dart';

/// One thing to buy, in its friendliest unit (V2-C-02).
typedef ShoppingItem = ({
  Ingredient ingredient,
  double amount,
  IngredientUnit unit,
});

typedef ShoppingList = ({
  List<ShoppingItem> items,

  /// Prep lines with no recipe (custom items included), by name.
  List<({String label, String? productId})> withoutRecipe,
});

/// Multiplies [prep] quantities by their recipe lines and adds them up per
/// ingredient. A variant uses its own lines when it has any, else the
/// product's "all sizes" lines. Amounts are added in base units (g, ml,
/// pcs), so kg and g lines of one ingredient combine.
ShoppingList shoppingList(
  Iterable<PrepLine> prep, {
  required List<RecipeLine> recipes,
  required Map<String, Ingredient> ingredients,
}) {
  final totals = <String, double>{};
  final missing = <String, String?>{};
  for (final p in prep) {
    final parts = p.key.split(':');
    final productId = parts.first == 'custom' ? null : parts.first;
    final variantId = parts.length > 1 && parts[1].isNotEmpty ? parts[1] : null;
    final forProduct = [
      for (final r in recipes)
        if (r.productId == productId) r,
    ];
    final own = [
      for (final r in forProduct)
        if (variantId != null && r.variantId == variantId) r,
    ];
    final lines = own.isNotEmpty
        ? own
        : [
            for (final r in forProduct)
              if (r.variantId == null) r,
          ];
    if (lines.isEmpty) {
      missing[p.variantName == null ? p.name : '${p.name} (${p.variantName})'] =
          productId;
      continue;
    }
    for (final r in lines) {
      final i = ingredients[r.ingredientId];
      if (i == null) continue;
      final base = toBaseUnit(r.quantity * p.quantity, i.unit);
      totals[i.id] = (totals[i.id] ?? 0) + base.amount;
    }
  }
  final items =
      [
        for (final MapEntry(key: id, value: amount) in totals.entries)
          () {
            final i = ingredients[id]!;
            final shown = readableUnit(amount, toBaseUnit(1, i.unit).unit);
            return (ingredient: i, amount: shown.amount, unit: shown.unit);
          }(),
      ]..sort(
        (a, b) => a.ingredient.name.toLowerCase().compareTo(
          b.ingredient.name.toLowerCase(),
        ),
      );
  final names = missing.keys.toList()..sort();
  return (
    items: items,
    withoutRecipe: [
      for (final n in names) (label: n, productId: missing[n]),
    ],
  );
}
