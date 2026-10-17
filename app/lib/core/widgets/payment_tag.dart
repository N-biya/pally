import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/order_enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';

extension PaymentStatusLabel on PaymentStatus {
  String label(AppLocalizations l10n) => switch (this) {
    PaymentStatus.unpaid => l10n.paymentUnpaid,
    PaymentStatus.partial => l10n.paymentPartial,
    PaymentStatus.paid => l10n.paymentPaid,
    PaymentStatus.overpaid => l10n.paymentOverpaid,
  };
}

/// Small payment chip, deliberately not a stamp (FE §3.2): outlined text in
/// the state colour; "Paid" sits on `successSoft`. Text always present.
class PaymentTag extends StatelessWidget {
  const PaymentTag(this.status, {super.key});

  final PaymentStatus status;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = switch (status) {
      PaymentStatus.unpaid => t.stamp,
      PaymentStatus.partial => t.warning,
      PaymentStatus.paid => t.success,
      PaymentStatus.overpaid => t.info,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: status == PaymentStatus.paid ? t.successSoft : null,
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.s8,
          vertical: 2,
        ),
        child: Text(
          status.label(context.l10n),
          style: context.type.caption.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
