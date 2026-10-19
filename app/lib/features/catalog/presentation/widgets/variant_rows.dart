import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// One editable variant line (name + price text).
class VariantDraft {
  VariantDraft({required this.id, String name = '', String price = ''})
    : name = TextEditingController(text: name),
      price = TextEditingController(text: price);

  final String id;
  final TextEditingController name;
  final TextEditingController price;
  String? nameError;
  String? priceError;

  void dispose() {
    name.dispose();
    price.dispose();
  }
}

/// Reorderable list of variant rows with remove buttons (CAT-03).
class VariantRows extends StatelessWidget {
  const VariantRows({
    required this.rows,
    required this.onReorder,
    required this.onRemove,
    super.key,
  });

  final List<VariantDraft> rows;
  final void Function(int from, int to) onReorder;
  final ValueChanged<VariantDraft> onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ReorderableListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      onReorder: onReorder,
      children: [
        for (final (i, v) in rows.indexed)
          Padding(
            key: ValueKey(v.id),
            padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ReorderableDragStartListener(
                  index: i,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.all(AppSpace.s12),
                    child: Icon(
                      PhosphorIconsRegular.dotsSixVertical,
                      semanticLabel: l10n.reorderHandle,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: ParchiInput(
                    label: l10n.productVariantName,
                    hint: l10n.productVariantNameHint,
                    controller: v.name,
                    error: v.nameError,
                  ),
                ),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  flex: 2,
                  child: ParchiInput(
                    label: l10n.productPrice,
                    controller: v.price,
                    error: v.priceError,
                    prefixText: 'Rs',
                    forceLtr: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.productRemoveVariant,
                  icon: const Icon(PhosphorIconsRegular.x),
                  onPressed: () => onRemove(v),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
