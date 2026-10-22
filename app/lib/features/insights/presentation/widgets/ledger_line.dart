import 'package:flutter/material.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/directional_icon.dart';
import 'package:parchi/core/widgets/painters.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// One ledger row: `Revenue ……………… Rs 86,400` (FE §5.16). [value] is
/// usually a `MoneyText` or an `Ltr` number in mono.
class LedgerLine extends StatelessWidget {
  const LedgerLine({
    required this.label,
    required this.value,
    super.key,
    this.onTap,
  });

  final String label;
  final Widget value;

  /// Shows a trailing arrow when set.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(label, style: context.type.bodyL),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: SizedBox(
              height: AppSpace.s12,
              child: CustomPaint(painter: DottedLeaderPainter(t.inkFaint)),
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          DefaultTextStyle.merge(
            style: context.type.numM.copyWith(color: t.ink),
            child: value,
          ),
          if (onTap != null) ...[
            const SizedBox(width: AppSpace.s4),
            DirectionalIcon(
              PhosphorIconsRegular.caretRight,
              color: t.inkMuted,
            ),
          ],
        ],
      ),
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}
