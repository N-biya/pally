import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/recipe.dart';
import 'package:parchi/features/prep/domain/prep_aggregation.dart';
import 'package:parchi/features/recipes/domain/shopping_list.dart';
import 'package:parchi/features/recipes/domain/units.dart';

import '../../helpers/sample_models.dart';

PrepLine prep(String key, String name, double qty, {String? variant}) =>
    PrepLine(key: key, name: name, variantName: variant)..quantity = qty;

Ingredient ing(String id, String name, IngredientUnit unit) =>
    fullIngredient().copyWith(id: id, name: name, unit: unit, deletedAt: null);

RecipeLine line(String product, String ingredient, double q, {String? v}) =>
    fullRecipeLine().copyWith(
      id: '$product$ingredient${v ?? ''}',
      productId: product,
      variantId: v,
      ingredientId: ingredient,
      quantity: q,
      deletedAt: null,
    );

void main() {
  final flour = ing('f', 'Flour', IngredientUnit.kg);
  final sugar = ing('s', 'Sugar', IngredientUnit.g);
  final eggs = ing('e', 'Eggs', IngredientUnit.pcs);
  final all = {
    for (final i in [flour, sugar, eggs]) i.id: i,
  };

  test('multiplies and adds per ingredient, in friendly units', () {
    final list = shoppingList(
      [
        prep('cake:big', 'Cake', 2, variant: '2 lb'),
        prep('cake:small', 'Cake', 3, variant: '1 lb'),
        prep('brownie:', 'Brownies', 10),
        prep('custom:hamper', 'Hamper', 1),
      ],
      recipes: [
        // The 2 lb cake has its own recipe; other sizes use "all sizes".
        line('cake', 'f', 0.5, v: 'big'),
        line('cake', 'f', 0.25),
        line('cake', 'e', 2),
        line('brownie', 's', 50),
        line('brownie', 'e', 0.5),
      ],
      ingredients: all,
    );
    String show(ShoppingItem i) =>
        '${i.ingredient.name} ${formatQuantity(i.amount)} ${i.unit.dbValue}';
    expect(list.items.map(show), [
      'Eggs 11 pcs', // 3 cakes × 2 + 10 brownies × 0.5
      'Flour 1.75 kg', // 2 × 0.5 + 3 × 0.25
      'Sugar 500 g',
    ]);
    expect(list.withoutRecipe, [(label: 'Hamper', productId: null)]);
  });

  test('base units: kg + g combine; small amounts stay in g', () {
    expect(toBaseUnit(1.5, IngredientUnit.kg).amount, 1500);
    expect(readableUnit(999, IngredientUnit.g).unit, IngredientUnit.g);
    expect(readableUnit(2500, IngredientUnit.ml), (
      amount: 2.5,
      unit: IngredientUnit.l,
    ));
    expect(formatQuantity(0.25), '0.25');
    expect(formatQuantity(3), '3');
  });
}
