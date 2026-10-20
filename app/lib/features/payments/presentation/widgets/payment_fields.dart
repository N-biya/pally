import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/money_input.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/payments/application/payment_form.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

extension PaymentKindLabel on PaymentKind {
  String label(AppLocalizations l10n) => switch (this) {
    PaymentKind.advance => l10n.payKindAdvance,
    PaymentKind.partial => l10n.payKindPartial,
    PaymentKind.finalPayment => l10n.payKindFinal,
    PaymentKind.refund => l10n.payKindRefund,
  };
}

/// Brand-neutral icons (FE §5.11: no JazzCash/Easypaisa logos).
IconData methodIcon(PaymentMethod m) => switch (m) {
  PaymentMethod.cash => PhosphorIconsRegular.money,
  PaymentMethod.jazzcash => PhosphorIconsRegular.deviceMobile,
  PaymentMethod.easypaisa => PhosphorIconsRegular.wallet,
  PaymentMethod.bankTransfer => PhosphorIconsRegular.bank,
  PaymentMethod.other => PhosphorIconsRegular.dotsThreeCircle,
};

/// Order #, total, paid, due.
class PaymentOrderSummary extends StatelessWidget {
  const PaymentOrderSummary({required this.form, super.key});

  final PaymentForm form;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget cell(String label, Widget value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.type.caption),
          value,
        ],
      ),
    );
    final due = form.duePaisa;
    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: context.tokens.paperSunken,
        borderRadius: BorderRadius.circular(AppRadius.slip),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.payForOrder(form.order.orderNumber),
            style: context.type.titleM,
          ),
          const SizedBox(height: AppSpace.s8),
          Row(
            children: [
              cell(l10n.orderTotal, MoneyText(form.order.totalPaisa)),
              cell(l10n.orderPaid, MoneyText(form.paidPaisa)),
              cell(
                l10n.orderDue,
                MoneyText(
                  due,
                  tone: due > 0 ? MoneyTone.due : MoneyTone.paid,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Amount (large, mono) with "Full due" and "Half" quick chips.
class PaymentAmountField extends StatelessWidget {
  const PaymentAmountField({
    required this.form,
    required this.controller,
    super.key,
  });

  final PaymentForm form;
  final TextEditingController controller;

  void _set(void Function() change) {
    change();
    controller.text = moneyInputText(form.amountPaisa);
    form.amountInvalid = false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final due = form.duePaisa;
    final missing = form.showErrors && form.amountPaisa <= 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ParchiInput(
          label: l10n.payAmount,
          controller: controller,
          prefixText: 'Rs',
          forceLtr: true,
          style: context.type.numL,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          error: form.amountInvalid
              ? l10n.moneyInvalid
              : missing
              ? l10n.payAmountRequired
              : null,
          onChanged: (v) {
            final paisa = v.trim().isEmpty ? 0 : parseMoneyInput(v);
            form
              ..amountInvalid = paisa == null
              ..amountPaisa = paisa ?? form.amountPaisa
              ..touch();
          },
        ),
        if (due > 0) ...[
          const SizedBox(height: AppSpace.s8),
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: [
              ActionChip(
                label: Text(l10n.payFullDue(formatMoney(due))),
                onPressed: () => _set(form.payFullDue),
              ),
              if (due >= 200)
                ActionChip(
                  label: Text(
                    l10n.payHalf(
                      formatMoney((due / 2 / 100).round() * 100),
                    ),
                  ),
                  onPressed: () => _set(form.payHalf),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// One-of chips for an enum (method, type).
class PaymentChoice<T> extends StatelessWidget {
  const PaymentChoice({
    required this.label,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.iconOf,
    super.key,
  });

  final String label;
  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final IconData Function(T)? iconOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: context.type.label),
      const SizedBox(height: AppSpace.s8),
      Wrap(
        spacing: AppSpace.s8,
        runSpacing: AppSpace.s8,
        children: [
          for (final v in values)
            ChoiceChip(
              avatar: iconOf == null ? null : Icon(iconOf!(v), size: 18),
              label: Text(labelOf(v)),
              selected: v == selected,
              onSelected: (_) => onSelected(v),
            ),
        ],
      ),
    ],
  );
}

/// Date, then time, for when a payment was made; null if cancelled.
Future<DateTime?> pickPaymentTime(
  BuildContext context,
  DateTime current,
) async {
  final local = current.toLocal();
  final day = await showDatePicker(
    context: context,
    initialDate: local,
    firstDate: DateTime(local.year - 1),
    lastDate: DateTime.now().add(const Duration(days: 1)),
  );
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(local),
  );
  final t = time ?? TimeOfDay.fromDateTime(local);
  return DateTime(day.year, day.month, day.day, t.hour, t.minute).toUtc();
}
