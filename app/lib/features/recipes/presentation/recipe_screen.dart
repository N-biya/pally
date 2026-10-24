import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/recipe.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/catalog/application/catalog_list.dart';
import 'package:parchi/features/recipes/data/recipe_repositories.dart';
import 'package:parchi/features/recipes/domain/units.dart';
import 'package:parchi/features/recipes/presentation/widgets/recipe_line_sheet.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/catalog/:productId/recipe` (V2-C-01): what one unit of the product
/// takes, for all sizes or per size.
class RecipeScreen extends ConsumerWidget {
  const RecipeScreen({required this.productId, super.key});

  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final entry = (ref.watch(catalogEntriesProvider).value ?? const [])
        .where((e) => e.product.id == productId)
        .firstOrNull;
    final lines =
        ref.watch(recipeForProductProvider(productId)).value ??
        const <RecipeLine>[];
    final ingredients = {
      for (final i in ref.watch(ingredientsProvider).value ?? <Ingredient>[])
        i.id: i,
    };
    final variants = entry?.variants ?? const [];
    final scopes = <String?>[null, for (final v in variants) v.id];

    Widget tile(RecipeLine line) {
      final i = ingredients[line.ingredientId];
      return ListTile(
        contentPadding: EdgeInsetsDirectional.zero,
        title: Text(i?.name ?? ''),
        subtitle: i == null
            ? null
            : Ltr(
                child: Text(
                  '${formatQuantity(line.quantity)} ${i.unit.label(l10n)}',
                ),
              ),
        trailing: IconButton(
          tooltip: l10n.delete,
          icon: const Icon(PhosphorIconsRegular.trash),
          onPressed: () => unawaited(
            ref.read(recipeLineRepositoryProvider).softDelete(line.id),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.recipeTitle(entry?.product.name ?? ''))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => unawaited(
          RecipeLineSheet.show(
            context,
            productId: productId,
            variants: variants,
          ),
        ),
        icon: const Icon(PhosphorIconsBold.plus),
        label: Text(l10n.recipeAddLine),
      ),
      body: lines.isEmpty
          ? ListView(
              children: [
                EmptyState(
                  icon: PhosphorIconsRegular.cookingPot,
                  headline: l10n.recipeEmptyTitle,
                  message: l10n.recipeEmptyBody,
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsetsDirectional.all(AppSpace.screen),
              children: [
                for (final s in scopes)
                  if (lines.any((l) => l.variantId == s)) ...[
                    SectionHeader(
                      s == null
                          ? l10n.recipeAllSizes
                          : variants.firstWhere((v) => v.id == s).name,
                    ),
                    for (final l in lines.where((l) => l.variantId == s))
                      tile(l),
                  ],
              ],
            ),
    );
  }
}
