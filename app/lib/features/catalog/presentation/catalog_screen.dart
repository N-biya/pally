import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/catalog/application/catalog_list.dart';
import 'package:parchi/features/catalog/data/product_repository.dart';
import 'package:parchi/features/catalog/presentation/widgets/product_tile.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Catalog list (CAT-02, FE §5.15): search, drag to reorder, archived
/// filter, empty state. Reordering is off while searching.
class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(String id) => unawaited(context.push(Routes.product(id)));

  Future<void> _reorder(List<CatalogEntry> rows, int from, int to) async {
    final ids = rows.map((e) => e.product.id).toList();
    final moved = ids.removeAt(from);
    ids.insert(to > from ? to - 1 : to, moved);
    await ref.read(productRepositoryProvider).reorder(ids);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final showArchived = ref.watch(catalogShowArchivedProvider);
    final entries = ref.watch(catalogEntriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.catalogTitle),
        actions: [
          IconButton(
            tooltip: l10n.menuCardShare,
            icon: const Icon(PhosphorIconsRegular.shareNetwork),
            onPressed: () => unawaited(context.push(Routes.menuCard)),
          ),
          IconButton(
            tooltip: l10n.catalogShowArchived,
            isSelected: showArchived,
            icon: const Icon(PhosphorIconsRegular.archive),
            selectedIcon: const Icon(PhosphorIconsFill.archive),
            onPressed: () =>
                ref.read(catalogShowArchivedProvider.notifier).toggle(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(Routes.newProductId),
        icon: const Icon(PhosphorIconsBold.plus),
        label: Text(l10n.catalogAddProduct),
      ),
      body: switch (entries) {
        AsyncData(value: final all) when all.isEmpty && !showArchived =>
          ListView(
            children: [
              EmptyState(
                illustration: const AppIllustration(Illustration.emptyCatalog),
                headline: l10n.catalogEmptyTitle,
                message: l10n.catalogEmptyBody,
                action: ParchiButton(
                  label: l10n.catalogAddProduct,
                  onPressed: () => _open(Routes.newProductId),
                ),
              ),
            ],
          ),
        AsyncData(value: final all) => _list(context, all),
        AsyncError() => Center(child: Text(l10n.authErrUnknown)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Widget _list(BuildContext context, List<CatalogEntry> all) {
    final l10n = context.l10n;
    final rows = all
        .where((e) => matchesCatalogQuery(e.product, _query))
        .toList();
    final searching = _query.trim().isNotEmpty;

    final search = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.screen,
        AppSpace.s8,
        AppSpace.screen,
        AppSpace.s8,
      ),
      child: ParchiInput(
        label: l10n.catalogSearch,
        controller: _search,
        textInputAction: TextInputAction.search,
        onChanged: (v) => setState(() => _query = v),
      ),
    );

    Widget tile(CatalogEntry e, int i) => Padding(
      key: ValueKey(e.product.id),
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.screen,
        0,
        AppSpace.screen,
        AppSpace.betweenSlips,
      ),
      child: ProductTile(
        entry: e,
        onTap: () => _open(e.product.id),
        trailing: searching
            ? null
            : ReorderableDragStartListener(
                index: i,
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(AppSpace.s12),
                  child: Icon(
                    PhosphorIconsRegular.dotsSixVertical,
                    semanticLabel: l10n.reorderHandle,
                  ),
                ),
              ),
      ),
    );

    if (searching) {
      return ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.s56 * 2),
        children: [
          search,
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.all(AppSpace.s24),
              child: Text(l10n.catalogNoMatches),
            ),
          for (final (i, e) in rows.indexed) tile(e, i),
        ],
      );
    }
    return ReorderableListView.builder(
      header: search,
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(bottom: AppSpace.s56 * 2),
      itemCount: rows.length,
      onReorder: (from, to) => unawaited(_reorder(rows, from, to)),
      itemBuilder: (_, i) => tile(rows[i], i),
    );
  }
}
