import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/synced_model.dart';

part 'recipe.freezed.dart';

/// Something bought to make products (V2-C-01).
@freezed
abstract class Ingredient with _$Ingredient implements SyncedModel {
  const factory Ingredient({
    required String id,
    required String businessId,
    required String name,
    required IngredientUnit unit,
    required DateTime createdAt,
    required DateTime updatedAt,
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
  }) = _Ingredient;
}

/// [quantity] of an ingredient (in its unit) per one unit of a product;
/// [variantId] null = every variant (V2-C-01).
@freezed
abstract class RecipeLine with _$RecipeLine implements SyncedModel {
  const factory RecipeLine({
    required String id,
    required String businessId,
    required String productId,
    required String ingredientId,
    required double quantity,
    required DateTime createdAt,
    required DateTime updatedAt,
    String? variantId,
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
  }) = _RecipeLine;
}
