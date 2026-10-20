import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/whatsapp_button.dart';
import 'package:parchi/features/customers/application/customer_detail.dart';

/// Khata panel (FE §5.14, PAY-05): outstanding, lifetime paid, order
/// count, then each order still owing with "Record payment", and a
/// payment reminder when there's a phone ([onRemind]).
class KhataPanel extends StatelessWidget {
  const KhataPanel({required this.khata, this.onRemind, super.key});

  final Khata khata;
  final VoidCallback? onRemind;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
                Ltr(
                  child: Text('${khata.orderCount}', style: context.type.numM),
                ),
              ),
            ],
          ),
          if (khata.open.isNotEmpty) ...[
            const Divider(height: AppSpace.s24),
            Text(l10n.khataOpenOrders, style: context.type.label),
            for (final v in khata.open)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.khataOrderLine(
                        v.order.orderNumber,
                        formatDate(
                          v.order.deliveryDate ?? v.order.createdAt,
                          l10n.localeName,
                        ),
                      ),
                      style: context.type.bodyM,
                    ),
                  ),
                  MoneyText(dueOn(v), tone: MoneyTone.due),
                  TextButton(
                    onPressed: () => unawaited(
                      context.push(Routes.newPayment(orderId: v.order.id)),
                    ),
                    child: Text(l10n.khataRecord),
                  ),
                ],
              ),
            if (onRemind != null) ...[
              const SizedBox(height: AppSpace.s8),
              WhatsAppButton(label: l10n.khataRemind, onPressed: onRemind),
            ],
          ],
        ],
      ),
    );
  }
}

/// The reminder text for the khata's open orders (MSG-03 swaps in the
/// seller's payment-reminder template).
String khataReminder(
  AppLocalizations l10n, {
  required String name,
  required Khata khata,
}) => l10n.khataReminderText(
  name,
  formatMoney(khata.open.fold(0, (sum, v) => sum + dueOn(v))),
  khata.open.map((v) => '#${v.order.orderNumber}').join(', '),
);
