import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/presentation/widgets/order_detail_panels.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

extension PaymentMethodLabel on PaymentMethod {
  String label(AppLocalizations l10n) => switch (this) {
    PaymentMethod.cash => l10n.methodCash,
    PaymentMethod.jazzcash => l10n.methodJazzCash,
    PaymentMethod.easypaisa => l10n.methodEasypaisa,
    PaymentMethod.bankTransfer => l10n.methodBank,
    PaymentMethod.other => l10n.methodOther,
  };
}

/// Subtotal … Due (stamp colour when owed), payments, Record payment.
class MoneyPanel extends StatelessWidget {
  const MoneyPanel({required this.entry, required this.payments, super.key});

  final OrderEntry entry;
  final List<Payment> payments;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final o = entry.order;
    final due = o.status == OrderStatus.cancelled
        ? 0
        : balance(totalPaisa: o.totalPaisa, paidPaisa: entry.view.paidPaisa);
    Widget line(String label, Widget value, {bool bold = false}) => Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSpace.s4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: bold ? context.type.label : context.type.bodyM,
            ),
          ),
          value,
        ],
      ),
    );
    return DetailPanel(
      title: l10n.orderMoney,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          line(l10n.orderSubtotal, MoneyText(o.subtotalPaisa)),
          if (o.deliveryChargePaisa > 0)
            line(l10n.orderDeliveryCharge, MoneyText(o.deliveryChargePaisa)),
          if (o.discountPaisa > 0)
            line(l10n.orderDiscount, MoneyText(-o.discountPaisa)),
          line(
            l10n.orderTotal,
            MoneyText(o.totalPaisa, style: context.type.numM),
            bold: true,
          ),
          line(l10n.orderPaid, MoneyText(entry.view.paidPaisa)),
          line(
            l10n.orderDue,
            MoneyText(
              due,
              tone: due > 0 ? MoneyTone.due : MoneyTone.paid,
              style: context.type.numM,
            ),
            bold: true,
          ),
          const Divider(),
          if (payments.isEmpty)
            Text(l10n.orderNoPayments, style: context.type.bodyM),
          for (final p in payments)
            InkWell(
              onTap: () => unawaited(context.push(Routes.payment(p.id))),
              child: line(
                '${p.kind == PaymentKind.refund ? '${l10n.orderRefund} · ' : ''}'
                '${p.method.label(l10n)} · ${formatDate(p.paidAt, l10n.localeName)}',
                MoneyText(
                  p.kind == PaymentKind.refund ? -p.amountPaisa : p.amountPaisa,
                ),
              ),
            ),
          const SizedBox(height: AppSpace.s8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ParchiButton(
              label: l10n.orderRecordPayment,
              variant: ParchiButtonVariant.secondary,
              icon: const Icon(PhosphorIconsRegular.coins),
              onPressed: () =>
                  unawaited(context.push(Routes.newPayment(orderId: o.id))),
            ),
          ),
        ],
      ),
    );
  }
}
