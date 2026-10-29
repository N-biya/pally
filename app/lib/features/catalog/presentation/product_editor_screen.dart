import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/catalog/application/product_form.dart';
import 'package:parchi/features/catalog/data/product_photos.dart';
import 'package:parchi/features/catalog/data/product_repository.dart';
import 'package:parchi/features/catalog/presentation/widgets/alias_chips.dart';
import 'package:parchi/features/catalog/presentation/widgets/variant_rows.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/catalog/:productId` (CAT-03, FE §5.15). `new` creates a product.
class ProductEditorScreen extends ConsumerWidget {
  const ProductEditorScreen({required this.productId, super.key});

  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(productForEditProvider(productId))) {
        AsyncData(:final value) => _Editor(existing: value),
        AsyncError() => Scaffold(
          body: Center(child: Text(context.l10n.authErrUnknown)),
        ),
        _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
      };
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.existing});
  final ProductWithVariants? existing;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  // Created once: parent rebuilds must not reset unsaved edits.
  late final ProductForm f = ProductForm(widget.existing);
  bool _saving = false;

  @override
  void dispose() {
    f.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!f.validate(context.l10n)) {
      setState(() {});
      return;
    }
    setState(() => _saving = true);
    try {
      final repo = ref.read(productRepositoryProvider);
      final (product, variants) = f.build(
        businessId: repo.businessId,
        now: DateTime.now().toUtc(),
        sortOrder: f.isNew ? await repo.nextSortOrder() : 0,
      );
      await repo.saveWithVariants(product, variants);
      // Order page picture: uploaded when online (best effort; sync
      // retries). Only for products shown on the page: the bucket is public.
      if (product.imagePath != null && product.isPublic) {
        final key = await ref
            .read(productPhotosProvider)
            .upload(repo.businessId, product.id, product.imagePath!);
        if (key != null && key != product.publicImagePath) {
          await repo.upsert(product.copyWith(publicImagePath: key));
        }
      }
      if (mounted) context.pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final ok = await ConfirmDestructiveSheet.show(
      context,
      title: l10n.productDeleteTitle,
      message: l10n.productDeleteBody,
    );
    if (!ok) return;
    await ref.read(productRepositoryProvider).deleteProduct(f.id);
    if (mounted) context.pop();
  }

  Future<void> _pickPhoto() async {
    final path = await ref.read(productPhotosProvider).pick(f.id);
    if (path == null) return;
    if (f.imagePath != null) {
      PaintingBinding.instance.imageCache.evict(FileImage(File(f.imagePath!)));
    }
    setState(() => f.imagePath = path);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: AppSpace.s16);
    return Scaffold(
      appBar: AppBar(
        title: Text(f.isNew ? l10n.productNew : l10n.productEdit),
        actions: [
          if (!f.isNew)
            IconButton(
              tooltip: l10n.recipeOpen,
              icon: const Icon(PhosphorIconsRegular.cookingPot),
              onPressed: () =>
                  unawaited(context.push(Routes.recipe(f.original!.id))),
            ),
          if (!f.isNew)
            IconButton(
              tooltip: l10n.productDelete,
              icon: const Icon(PhosphorIconsRegular.trash),
              onPressed: () => unawaited(_delete()),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          child: ParchiButton(
            label: l10n.save,
            expand: true,
            loading: _saving,
            onPressed: () => unawaited(_save()),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          _PhotoRow(
            path: f.imagePath,
            onPick: () => unawaited(_pickPhoto()),
            onRemove: () => setState(() => f.imagePath = null),
          ),
          gap,
          ParchiInput(
            label: l10n.productName,
            controller: f.name,
            error: f.nameError,
          ),
          gap,
          ParchiInput(label: l10n.productNameUr, controller: f.nameUr),
          gap,
          Text(l10n.productUnit, style: context.type.label),
          const SizedBox(height: AppSpace.s8),
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: [
              for (final u in ProductUnit.values)
                ChoiceChip(
                  label: Text(u.label(l10n)),
                  selected: f.unit == u,
                  onSelected: (_) => setState(() => f.unit = u),
                ),
            ],
          ),
          if (f.unit == ProductUnit.custom) ...[
            gap,
            ParchiInput(
              label: l10n.productUnitLabel,
              hint: l10n.productUnitLabelHint,
              controller: f.unitLabel,
              error: f.unitLabelError,
            ),
          ],
          gap,
          ParchiInput(
            label: l10n.productPrice,
            controller: f.price,
            error: f.priceError,
            prefixText: 'Rs',
            forceLtr: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          gap,
          ParchiInput(
            label: l10n.productDescription,
            controller: f.description,
            maxLines: 3,
          ),
          if (!f.isNew) ...[
            const SizedBox(height: AppSpace.s16),
            ParchiButton(
              label: l10n.recipeEditButton,
              variant: ParchiButtonVariant.secondary,
              expand: true,
              icon: const Icon(PhosphorIconsRegular.cookingPot),
              onPressed: () =>
                  unawaited(context.push(Routes.recipe(f.original!.id))),
            ),
          ],
          const SizedBox(height: AppSpace.s24),
          SectionHeader(l10n.productVariants),
          Text(l10n.productVariantsHelp, style: context.type.bodyM),
          const SizedBox(height: AppSpace.s8),
          VariantRows(
            rows: f.variants,
            onReorder: (from, to) => setState(() {
              final v = f.variants.removeAt(from);
              f.variants.insert(to > from ? to - 1 : to, v);
            }),
            onRemove: (v) => setState(() {
              f.variants.remove(v);
              v.dispose();
            }),
          ),
          ParchiButton(
            label: l10n.productAddVariant,
            variant: ParchiButtonVariant.secondary,
            icon: const Icon(PhosphorIconsRegular.plus),
            onPressed: () => setState(f.addVariant),
          ),
          const SizedBox(height: AppSpace.s24),
          AliasChips(
            aliases: f.aliases,
            onChanged: (a) => setState(() => f.aliases = a),
          ),
          gap,
          ParchiInput(
            label: l10n.productCapacity,
            helper: l10n.productCapacityHelp,
            controller: f.capacity,
            error: f.capacityError,
            forceLtr: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          SwitchListTile(
            contentPadding: EdgeInsetsDirectional.zero,
            title: Text(l10n.productActive),
            value: f.active,
            onChanged: (v) => setState(() => f.active = v),
          ),
        ],
      ),
    );
  }
}

class _PhotoRow extends StatelessWidget {
  const _PhotoRow({
    required this.path,
    required this.onPick,
    required this.onRemove,
  });

  final String? path;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    final has = path != null && File(path!).existsSync();
    return Row(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: t.paperSunken,
            borderRadius: BorderRadius.circular(AppRadius.chip),
          ),
          clipBehavior: Clip.antiAlias,
          child: has
              ? Image.file(File(path!), fit: BoxFit.cover, cacheWidth: 216)
              : Icon(PhosphorIconsRegular.image, color: t.inkMuted),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Wrap(
            children: [
              ParchiButton(
                label: has ? l10n.productChangePhoto : l10n.productAddPhoto,
                variant: ParchiButtonVariant.text,
                onPressed: onPick,
              ),
              if (has)
                ParchiButton(
                  label: l10n.productRemovePhoto,
                  variant: ParchiButtonVariant.text,
                  onPressed: onRemove,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
