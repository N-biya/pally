import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

enum DuplicateChoice { openExisting, changeId }

/// PAY-7 / PSEC-01: a transaction ID that's already been used **can't** be
/// saved again — no "save anyway". The seller can open the payment that has
/// it, or go back and correct the ID (FE §12.3).
Future<DuplicateChoice> showDuplicatePayment(
  BuildContext context, {
  required Payment duplicate,
  required int orderNumber,
}) async {
  final choice = await showModalBottomSheet<DuplicateChoice>(
    context: context,
    builder: (context) {
      final l10n = context.l10n;
      final t = context.tokens;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(PhosphorIconsRegular.prohibit, color: t.danger),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Text(
                      l10n.payDuplicateTitle,
                      style: context.type.titleM,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.s8),
              Text(
                l10n.payDuplicateBody(
                  orderNumber,
                  formatMoney(duplicate.amountPaisa),
                  formatDate(duplicate.paidAt, l10n.localeName),
                ),
                style: context.type.bodyL,
              ),
              const SizedBox(height: AppSpace.s24),
              ParchiButton(
                label: l10n.payDuplicateOpen,
                expand: true,
                onPressed: () =>
                    Navigator.of(context).pop(DuplicateChoice.openExisting),
              ),
              const SizedBox(height: AppSpace.s8),
              ParchiButton(
                label: l10n.payDuplicateChange,
                variant: ParchiButtonVariant.text,
                expand: true,
                onPressed: () =>
                    Navigator.of(context).pop(DuplicateChoice.changeId),
              ),
            ],
          ),
        ),
      );
    },
  );
  return choice ?? DuplicateChoice.changeId;
}
