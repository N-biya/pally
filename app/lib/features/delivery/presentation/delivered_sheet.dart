import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/money_input.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/delivery/application/delivery_list.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/data/order_service.dart';

/// "✓ Delivered" (DLV-02, FE §5.13): asks what cash was collected, then
/// marks the order Delivered and records that cash as a final payment.
Future<void> markDelivered(
  BuildContext context,
  WidgetRef ref,
  OrderEntry entry,
) async {
  final cash = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    builder: (_) => DeliveredSheet(entry: entry),
  );
  if (cash == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  await ref.read(orderServiceProvider).deliver(entry.order.id, cashPaisa: cash);
  messenger.showSnackBar(
    SnackBar(content: Text(l10n.dlvDone(entry.order.orderNumber))),
  );
}

/// Pops with the cash collected in paisa (0 = none), or null if dismissed.
class DeliveredSheet extends StatefulWidget {
  const DeliveredSheet({required this.entry, super.key});

  final OrderEntry entry;

  @override
  State<DeliveredSheet> createState() => _DeliveredSheetState();
}

class _DeliveredSheetState extends State<DeliveredSheet> {
  bool _other = false;
  final _amount = TextEditingController();
  int? _paisa;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final due = toCollect(widget.entry);
    void done(int cash) => Navigator.of(context).pop(cash);
    return SafeArea(
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: AppSpace.s24,
          end: AppSpace.s24,
          top: AppSpace.s24,
          bottom: AppSpace.s24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.dlvSheetTitle(widget.entry.order.orderNumber),
              style: context.type.titleL,
            ),
            const SizedBox(height: AppSpace.s16),
            if (due == 0)
              FilledButton(
                onPressed: () => done(0),
                child: Text(l10n.dlvConfirm),
              )
            else if (!_other) ...[
              Text(
                l10n.dlvCollectedQ(formatMoney(due)),
                style: context.type.bodyL,
              ),
              const SizedBox(height: AppSpace.s16),
              FilledButton(
                onPressed: () => done(due),
                child: Text(l10n.dlvYesFull),
              ),
              const SizedBox(height: AppSpace.s8),
              OutlinedButton(
                onPressed: () => setState(() => _other = true),
                child: Text(l10n.dlvDifferent),
              ),
              TextButton(
                onPressed: () => done(0),
                child: Text(l10n.dlvNotCollected),
              ),
            ] else ...[
              ParchiInput(
                label: l10n.dlvAmountCollected,
                controller: _amount,
                prefixText: 'Rs',
                forceLtr: true,
                style: context.type.numL,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (v) => setState(
                  () => _paisa = v.trim().isEmpty ? null : parseMoneyInput(v),
                ),
              ),
              const SizedBox(height: AppSpace.s16),
              FilledButton(
                onPressed: _paisa == null ? null : () => done(_paisa!),
                child: Text(l10n.dlvConfirm),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
