import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/features/customers/application/customer_detail.dart';

/// Khata panel (FE §5.14): outstanding, lifetime paid, order count.
/// Outstanding uses the stamp tone when > 0.
class KhataPanel extends StatelessWidget {
  const KhataPanel({required this.khata, super.key});

  final Khata khata;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    Widget cell(String label, Widget value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.type.caption),
          const SizedBox(height: AppSpace.s4),
          value,
        ],
      ),
    );
    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: t.paperRaised,
        border: Border.all(color: t.rule),
        borderRadius: BorderRadius.circular(AppRadius.slip),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          cell(
            l10n.khataOutstanding,
            MoneyText(
              khata.outstandingPaisa,
              tone: khata.outstandingPaisa > 0
                  ? MoneyTone.due
                  : MoneyTone.neutral,
            ),
          ),
          cell(l10n.khataLifetime, MoneyText(khata.lifetimePaidPaisa)),
          cell(
            l10n.khataOrders,
            Ltr(child: Text('${khata.orderCount}', style: context.type.numM)),
          ),
        ],
      ),
    );
  }
}
