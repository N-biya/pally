import 'dart:async';

import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/quantity_stepper.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/orders/application/order_form.dart';
import 'package:parchi/features/orders/presentation/widgets/item_picker_sheet.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// The order's lines with steppers; tap a line to change it (ORD-02).
class OrderLinesSection extends StatelessWidget {
  const OrderLinesSection({
    required this.form,
    super.key,
    this.error,
    this.warnings = const [],
    this.wrapLine,
  });

  /// Decorates line `i` (e.g. AI confidence on review).
  final Widget Function(int i, Widget row)? wrapLine;

  final OrderForm form;
  final String? error;

  /// Capacity warnings (ORD-08), shown under the lines.
  final List<String> warnings;

  Future<void> _add(BuildContext context) async {
    final line = await ItemPickerSheet.show(context);
    if (line != null) form.addLine(line);
  }

  Future<void> _edit(BuildContext context, int i) async {
    final line = await ItemPickerSheet.show(context, initial: form.lines[i]);
    if (line != null) form.replaceLine(i, line);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.orderItems),
        if (form.lines.isEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s8),
            child: Text(
              error ?? l10n.orderItemsEmpty,
              style: context.type.bodyM.copyWith(
                color: error == null ? t.inkMuted : t.danger,
              ),
            ),
          ),
        for (final (i, l) in form.lines.indexed)
          (wrapLine ?? (_, w) => w)(
            i,
            InkWell(
              onTap: () => unawaited(_edit(context, i)),
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  vertical: AppSpace.s8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.variantName == null
                                ? l.name
                                : '${l.name} (${l.variantName})',
                            style: context.type.bodyL,
                          ),
                          if (l.note != null)
                            Text(
                              l.note!,
                              style: context.type.caption.copyWith(
                                fontStyle: FontStyle.italic,
                                color: t.inkMuted,
                              ),
                            ),
                          MoneyText(l.totalPaisa),
                        ],
                      ),
                    ),
                    QuantityStepper(
                      value: l.quantity,
                      step: l.step,
                      min: l.step,
                      decimals: l.step < 1 ? 1 : 0,
                      onChanged: (q) => form.setQuantity(i, q),
                    ),
                    IconButton(
                      tooltip: l10n.orderRemoveItem,
                      icon: const Icon(PhosphorIconsRegular.x),
                      onPressed: () => form.removeLine(i),
                    ),
                  ],
                ),
              ),
            ),
          ),
        for (final w in warnings)
          Container(
            margin: const EdgeInsetsDirectional.only(top: AppSpace.s8),
            padding: const EdgeInsetsDirectional.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: t.highlight,
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: Row(
              children: [
                Icon(PhosphorIconsRegular.warning, color: t.onHighlight),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(
                    w,
                    style: context.type.bodyM.copyWith(color: t.onHighlight),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpace.s8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ParchiButton(
            label: l10n.orderAddItem,
            variant: ParchiButtonVariant.secondary,
            icon: const Icon(PhosphorIconsRegular.plus),
            onPressed: () => unawaited(_add(context)),
          ),
        ),
      ],
    );
  }
}
