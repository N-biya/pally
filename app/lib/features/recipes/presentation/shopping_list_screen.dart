import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/recipe.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/share.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/prep/data/prep_checks_repository.dart';
import 'package:parchi/features/prep/domain/prep_aggregation.dart';
import 'package:parchi/features/recipes/data/recipe_repositories.dart';
import 'package:parchi/features/recipes/domain/shopping_list.dart';
import 'package:parchi/features/recipes/domain/units.dart';
import 'package:parchi/features/recipes/presentation/widgets/recipe_line_sheet.dart';
import 'package:parchi/features/today/application/today.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/shopping` (V2-C-02): what to buy for the open orders due in a date
/// range (next 7 days by default), from the recipes. Ticks are kept on this
/// phone, keyed to the range's first day.
class ShoppingListScreen extends ConsumerStatefulWidget {
  const ShoppingListScreen({super.key, this.now});

  /// Fixed clock for tests.
  final DateTime? now;

  @override
  ConsumerState<ShoppingListScreen> createState() => _ShoppingListState();
}

class _ShoppingListState extends ConsumerState<ShoppingListScreen> {
  late DateTime _from = karachiDay(widget.now ?? DateTime.now());
  late DateTime _to = _from.add(const Duration(days: 6));

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: _from, end: _to),
      firstDate: DateTime(_from.year - 1),
      lastDate: DateTime(_from.year + 1),
    );
    if (picked == null) return;
    DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    setState(() {
      _from = day(picked.start);
      _to = day(picked.end);
    });
  }

  ShoppingList? _list() {
    final entries = ref.watch(orderEntriesProvider).value;
    final recipes = ref.watch(allRecipeLinesProvider).value;
    final ingredients = ref.watch(ingredientsProvider).value;
    if (entries == null || recipes == null || ingredients == null) return null;
    final views = [
      for (
        var d = _from;
        !d.isAfter(_to);
        d = DateTime.utc(d.year, d.month, d.day + 1)
      )
        for (final e in ordersForDay(entries, d)) e.view,
    ];
    final prep = aggregatePrep(views, includeNew: true, byWindow: false);
    return shoppingList(
      [for (final g in prep) ...g.lines],
      recipes: recipes,
      ingredients: {for (final i in ingredients) i.id: i},
    );
  }

  String _line(ShoppingItem i) =>
      '${i.ingredient.name}: ${formatQuantity(i.amount)} '
      '${i.unit.label(context.l10n)}';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final list = _list();
    final ticked = ref.watch(prepChecksProvider(_from)).value ?? const {};
    final range =
        '${formatDate(_from, l10n.localeName)} – '
        '${formatDate(_to, l10n.localeName)}';
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.shoppingTitle),
        actions: [
          IconButton(
            tooltip: l10n.shoppingDates,
            icon: const Icon(PhosphorIconsRegular.calendarBlank),
            onPressed: () => unawaited(_pickRange()),
          ),
          if (list != null && list.items.isNotEmpty)
            IconButton(
              tooltip: l10n.shoppingShare,
              icon: const Icon(PhosphorIconsRegular.shareNetwork),
              onPressed: () => unawaited(
                ref.read(sharerProvider)(
                  text: [
                    '${l10n.shoppingTitle} ($range)',
                    for (final i in list.items) '- ${_line(i)}',
                  ].join('\n'),
                ),
              ),
            ),
        ],
      ),
      body: list == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsetsDirectional.all(AppSpace.screen),
              children: [
                Text(range, style: context.type.titleM),
                if (list.items.isEmpty)
                  EmptyState(
                    icon: PhosphorIconsRegular.shoppingCart,
                    headline: l10n.shoppingEmptyTitle,
                    message: l10n.shoppingEmptyBody,
                    action: ParchiButton(
                      label: l10n.shoppingSetUpRecipes,
                      variant: ParchiButtonVariant.secondary,
                      onPressed: () => unawaited(context.push(Routes.catalog)),
                    ),
                  ),
                for (final i in list.items)
                  CheckboxListTile(
                    contentPadding: EdgeInsetsDirectional.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: ticked.contains(_key(i.ingredient)),
                    title: Text(i.ingredient.name),
                    secondary: Ltr(
                      child: Text(
                        '${formatQuantity(i.amount)} ${i.unit.label(l10n)}',
                        style: context.type.numM,
                      ),
                    ),
                    onChanged: (v) => unawaited(
                      ref
                          .read(prepChecksRepositoryProvider)
                          .set(_from, _key(i.ingredient), checked: v ?? false),
                    ),
                  ),
                if (list.withoutRecipe.isNotEmpty) ...[
                  SectionHeader(l10n.shoppingNoRecipe),
                  Text(l10n.shoppingNoRecipeHint, style: context.type.caption),
                  Wrap(
                    spacing: AppSpace.s8,
                    children: [
                      for (final m in list.withoutRecipe)
                        ActionChip(
                          avatar: const Icon(PhosphorIconsRegular.cookingPot),
                          label: Text(m.label),
                          onPressed: m.productId == null
                              ? null
                              : () => unawaited(
                                  context.push(Routes.recipe(m.productId!)),
                                ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }

  static String _key(Ingredient i) => 'ingredient:${i.id}';
}
