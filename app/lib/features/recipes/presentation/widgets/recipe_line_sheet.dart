import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/recipe.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/recipes/data/recipe_repositories.dart';
import 'package:uuid/uuid.dart';

extension IngredientUnitLabel on IngredientUnit {
  String label(AppLocalizations l10n) => switch (this) {
    IngredientUnit.g => l10n.unitGram,
    IngredientUnit.kg => l10n.unitKg,
    IngredientUnit.ml => l10n.unitMl,
    IngredientUnit.l => l10n.unitLitre,
    IngredientUnit.pcs => l10n.unitPieces,
  };
}

/// Adds one recipe line (V2-C-01): an existing or new ingredient, which
/// size it's for, and how much one unit takes.
class RecipeLineSheet extends ConsumerStatefulWidget {
  const RecipeLineSheet({
    required this.productId,
    required this.variants,
    super.key,
  });

  final String productId;
  final List<ProductVariant> variants;

  static Future<void> show(
    BuildContext context, {
    required String productId,
    required List<ProductVariant> variants,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => RecipeLineSheet(productId: productId, variants: variants),
  );

  @override
  ConsumerState<RecipeLineSheet> createState() => _RecipeLineSheetState();
}

class _RecipeLineSheetState extends ConsumerState<RecipeLineSheet> {
  final _name = TextEditingController();
  final _qty = TextEditingController();
  Ingredient? _picked;
  IngredientUnit _unit = IngredientUnit.g;
  String? _variantId;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _qty.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final qty = double.tryParse(_qty.text.trim().replaceAll(',', '.'));
    final name = _name.text.trim();
    if ((_picked == null && name.isEmpty) || qty == null || qty <= 0) {
      setState(() => _error = l10n.recipeLineInvalid);
      return;
    }
    final now = DateTime.now().toUtc();
    final ingredients = ref.read(ingredientRepositoryProvider);
    final ingredient =
        _picked ??
        await ingredients.upsert(
          Ingredient(
            id: const Uuid().v7(),
            businessId: ingredients.businessId,
            name: name,
            unit: _unit,
            createdAt: now,
            updatedAt: now,
          ),
        );
    await ref
        .read(recipeLineRepositoryProvider)
        .upsert(
          RecipeLine(
            id: const Uuid().v7(),
            businessId: ingredients.businessId,
            productId: widget.productId,
            variantId: _variantId,
            ingredientId: ingredient.id,
            quantity: qty,
            createdAt: now,
            updatedAt: now,
          ),
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final all = ref.watch(ingredientsProvider).value ?? const [];
    const gap = SizedBox(height: AppSpace.s12);
    final unit = _picked?.unit ?? _unit;
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppSpace.screen,
        end: AppSpace.screen,
        top: AppSpace.s24,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpace.s16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.recipeAddLine, style: context.type.titleM),
            gap,
            if (all.isNotEmpty) ...[
              DropdownButtonFormField<Ingredient?>(
                initialValue: _picked,
                decoration: InputDecoration(labelText: l10n.recipeIngredient),
                items: [
                  DropdownMenuItem(child: Text(l10n.recipeNewIngredient)),
                  for (final i in all)
                    DropdownMenuItem(
                      value: i,
                      child: Text('${i.name} (${i.unit.label(l10n)})'),
                    ),
                ],
                onChanged: (i) => setState(() => _picked = i),
              ),
              gap,
            ],
            if (_picked == null) ...[
              ParchiInput(label: l10n.recipeIngredientName, controller: _name),
              gap,
              Wrap(
                spacing: AppSpace.s8,
                children: [
                  for (final u in IngredientUnit.values)
                    ChoiceChip(
                      label: Text(u.label(l10n)),
                      selected: u == _unit,
                      onSelected: (_) => setState(() => _unit = u),
                    ),
                ],
              ),
              gap,
            ],
            if (widget.variants.isNotEmpty) ...[
              DropdownButtonFormField<String?>(
                initialValue: _variantId,
                decoration: InputDecoration(labelText: l10n.recipeForSize),
                items: [
                  DropdownMenuItem(child: Text(l10n.recipeAllSizes)),
                  for (final v in widget.variants)
                    DropdownMenuItem(value: v.id, child: Text(v.name)),
                ],
                onChanged: (v) => setState(() => _variantId = v),
              ),
              gap,
            ],
            ParchiInput(
              label: l10n.recipePerUnit(unit.label(l10n)),
              controller: _qty,
              forceLtr: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              error: _error,
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: AppSpace.s16),
            ParchiButton(label: l10n.save, expand: true, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
