import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/mappers/wire_base.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/recipe.dart';
import 'package:parchi/core/sync/wire.dart';

extension IngredientRowMapper on IngredientRow {
  Ingredient toDomain() => Ingredient(
    id: id,
    businessId: businessId,
    name: name,
    unit: unit,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );
}

extension IngredientMapper on Ingredient {
  IngredientRow toRow() => IngredientRow(
    id: id,
    businessId: businessId,
    name: name,
    unit: unit,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );

  WireRow toWire() => {
    ...baseToWire(this),
    'name': name,
    'unit': unit.dbValue,
  };
}

Ingredient ingredientFromWire(WireRow j) => Ingredient(
  id: j.str('id'),
  businessId: j.str('business_id'),
  name: j.str('name'),
  unit: dbEnumFrom(IngredientUnit.values, j.str('unit')),
  createdAt: j.ts('created_at'),
  updatedAt: j.ts('updated_at'),
  serverUpdatedAt: j.tsOrNull('server_updated_at'),
  deletedAt: j.tsOrNull('deleted_at'),
);

extension RecipeLineRowMapper on RecipeLineRow {
  RecipeLine toDomain() => RecipeLine(
    id: id,
    businessId: businessId,
    productId: productId,
    variantId: variantId,
    ingredientId: ingredientId,
    quantity: quantity,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );
}

extension RecipeLineMapper on RecipeLine {
  RecipeLineRow toRow() => RecipeLineRow(
    id: id,
    businessId: businessId,
    productId: productId,
    variantId: variantId,
    ingredientId: ingredientId,
    quantity: quantity,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );

  WireRow toWire() => {
    ...baseToWire(this),
    'product_id': productId,
    'variant_id': variantId,
    'ingredient_id': ingredientId,
    'quantity': quantityToWire(quantity),
  };
}

RecipeLine recipeLineFromWire(WireRow j) => RecipeLine(
  id: j.str('id'),
  businessId: j.str('business_id'),
  productId: j.str('product_id'),
  variantId: j.strOrNull('variant_id'),
  ingredientId: j.str('ingredient_id'),
  quantity: quantityFromWire(j['quantity']),
  createdAt: j.ts('created_at'),
  updatedAt: j.ts('updated_at'),
  serverUpdatedAt: j.tsOrNull('server_updated_at'),
  deletedAt: j.tsOrNull('deleted_at'),
);
