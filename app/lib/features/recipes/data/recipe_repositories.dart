import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show StreamProviderFamily;
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/data/synced_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/mappers/recipe_mappers.dart';
import 'package:parchi/core/db/tables/synced_tables.dart';
import 'package:parchi/core/models/recipe.dart';

/// Ingredients (V2-C-01).
class IngredientRepository
    extends SyncedRepository<Ingredients, IngredientRow, Ingredient> {
  IngredientRepository(super.db, {required super.businessId, super.clock});

  @override
  $IngredientsTable get table => db.ingredients;
  @override
  IngredientRow toRow(Ingredient model) => model.toRow();
  @override
  Ingredient toDomain(IngredientRow row) => row.toDomain();
  @override
  Map<String, Object?> toWire(Ingredient model) => model.toWire();
  @override
  Ingredient stamp(
    Ingredient model, {
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) => model.copyWith(updatedAt: updatedAt, deletedAt: deletedAt);

  Stream<List<Ingredient>> watchByName() =>
      (live()..orderBy([(i) => OrderingTerm.asc(i.name)])).watch().map(
        (rows) => [for (final r in rows) r.toDomain()],
      );
}

/// Recipe lines (V2-C-01).
class RecipeLineRepository
    extends SyncedRepository<RecipeLines, RecipeLineRow, RecipeLine> {
  RecipeLineRepository(super.db, {required super.businessId, super.clock});

  @override
  $RecipeLinesTable get table => db.recipeLines;
  @override
  RecipeLineRow toRow(RecipeLine model) => model.toRow();
  @override
  RecipeLine toDomain(RecipeLineRow row) => row.toDomain();
  @override
  Map<String, Object?> toWire(RecipeLine model) => model.toWire();
  @override
  RecipeLine stamp(
    RecipeLine model, {
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) => model.copyWith(updatedAt: updatedAt, deletedAt: deletedAt);

  Stream<List<RecipeLine>> watchLive({String? productId}) {
    final q = live();
    if (productId != null) q.where((l) => l.productId.equals(productId));
    return q.watch().map((rows) => [for (final r in rows) r.toDomain()]);
  }
}

final ingredientRepositoryProvider = Provider<IngredientRepository>(
  (ref) => IngredientRepository(
    ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
  ),
);

final recipeLineRepositoryProvider = Provider<RecipeLineRepository>(
  (ref) => RecipeLineRepository(
    ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
  ),
);

final ingredientsProvider = StreamProvider<List<Ingredient>>(
  (ref) => ref.watch(ingredientRepositoryProvider).watchByName(),
);

final allRecipeLinesProvider = StreamProvider<List<RecipeLine>>(
  (ref) => ref.watch(recipeLineRepositoryProvider).watchLive(),
);

final StreamProviderFamily<List<RecipeLine>, String> recipeForProductProvider =
    StreamProvider.family(
      (ref, productId) => ref
          .watch(recipeLineRepositoryProvider)
          .watchLive(productId: productId),
    );
