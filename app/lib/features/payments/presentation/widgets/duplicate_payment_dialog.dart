import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/payment.dart';

/// PAY-3: a reused transaction ID needs an explicit "Save anyway".
Future<bool> confirmDuplicatePayment(
  BuildContext context, {
  required Payment duplicate,
  required int orderNumber,
}) async {
  final l10n = context.l10n;
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: Text(l10n.payDuplicateTitle),
      content: Text(
        l10n.payDuplicateBody(
          orderNumber,
          formatMoney(duplicate.amountPaisa),
          formatDate(duplicate.paidAt, l10n.localeName),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.paySaveAnyway),
        ),
      ],
    ),
  );
  return ok ?? false;
}
