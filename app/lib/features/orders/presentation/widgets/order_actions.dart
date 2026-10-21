import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/directional_icon.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:parchi/features/orders/data/order_service.dart';
import 'package:parchi/features/orders/domain/order_status_flow.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Status actions shared by the list, Today and order detail (ORD-03/05).
abstract final class OrderActions {
  /// Moves [o] one step on (pickup skips "Out for delivery"), with an Undo
  /// snackbar. No-op at the end of the path.
  static Future<void> advance(
    BuildContext context,
    WidgetRef ref,
    Order o,
  ) async {
    final next = OrderStatusFlow.nextFor(o);
    if (next == null) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(orderServiceProvider);
    await service.transition(o.id, next);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.orderMovedTo(o.orderNumber, next.label(l10n))),
          // With an action, SnackBars stay until tapped unless told not to.
          persist: false,
          action: SnackBarAction(
            label: l10n.undo,
            onPressed: () => unawaited(service.undoTransition(o)),
          ),
        ),
      );
  }

  /// Asks for a reason, then cancels. Returns whether it was cancelled.
  static Future<bool> cancel(
    BuildContext context,
    WidgetRef ref,
    Order o,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CancelSheet(orderNumber: o.orderNumber),
    );
    if (reason == null) return false;
    await ref
        .read(orderServiceProvider)
        .transition(o.id, OrderStatus.cancelled, reason: reason);
    messenger.showSnackBar(SnackBar(content: Text(l10n.orderCancelled)));
    return true;
  }

  /// Repeat order (ORD-07): asks for the new date, then opens the copy.
  static Future<void> duplicate(
    BuildContext context,
    WidgetRef ref,
    Order o,
  ) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final today = karachiDay(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      helpText: l10n.orderDuplicateDate,
      initialDate: DateTime(today.year, today.month, today.day),
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 2),
    );
    if (picked == null) return;
    final copy = await ref
        .read(orderServiceProvider)
        .duplicate(o.id, DateTime.utc(picked.year, picked.month, picked.day));
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.orderDuplicated(copy.orderNumber))),
    );
    if (context.mounted) unawaited(context.push(Routes.order(copy.id)));
  }

  /// Long-press menu (FE §5.5): open, edit, advance, cancel.
  static Future<void> quickActions(
    BuildContext context,
    WidgetRef ref,
    Order o,
  ) async {
    final l10n = context.l10n;
    final next = OrderStatusFlow.nextFor(o);
    final canCancel =
        o.status != OrderStatus.cancelled && o.status != OrderStatus.delivered;
    final pick = await showModalBottomSheet<_Quick>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const DirectionalIcon(PhosphorIconsRegular.arrowRight),
              title: Text(l10n.orderOpen),
              onTap: () => Navigator.of(sheet).pop(_Quick.open),
            ),
            ListTile(
              leading: const Icon(PhosphorIconsRegular.pencilSimple),
              title: Text(l10n.orderEdit),
              onTap: () => Navigator.of(sheet).pop(_Quick.edit),
            ),
            if (next != null)
              ListTile(
                leading: const Icon(PhosphorIconsRegular.stamp),
                title: Text(l10n.orderMarkAs(next.label(l10n))),
                onTap: () => Navigator.of(sheet).pop(_Quick.advance),
              ),
            if (canCancel)
              ListTile(
                leading: Icon(
                  PhosphorIconsRegular.xCircle,
                  color: context.tokens.danger,
                ),
                title: Text(l10n.orderCancel),
                onTap: () => Navigator.of(sheet).pop(_Quick.cancel),
              ),
          ],
        ),
      ),
    );
    if (pick == null || !context.mounted) return;
    switch (pick) {
      case _Quick.open:
        unawaited(context.push(Routes.order(o.id)));
      case _Quick.edit:
        unawaited(context.push(Routes.editOrder(o.id)));
      case _Quick.advance:
        await advance(context, ref, o);
      case _Quick.cancel:
        await cancel(context, ref, o);
    }
  }
}

enum _Quick { open, edit, advance, cancel }

class _CancelSheet extends StatefulWidget {
  const _CancelSheet({required this.orderNumber});
  final int orderNumber;

  @override
  State<_CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends State<_CancelSheet> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _confirm() {
    final r = _reason.text.trim();
    if (r.isEmpty) {
      setState(() => _error = context.l10n.orderCancelReasonRequired);
      return;
    }
    Navigator.of(context).pop(r);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppSpace.screen,
        end: AppSpace.screen,
        top: AppSpace.s24,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpace.s16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.orderCancelTitle(widget.orderNumber),
            style: context.type.titleM,
          ),
          const SizedBox(height: AppSpace.s16),
          ParchiInput(
            label: l10n.orderCancelReason,
            hint: l10n.orderCancelReasonHint,
            controller: _reason,
            error: _error,
          ),
          const SizedBox(height: AppSpace.s24),
          ParchiButton(
            label: l10n.orderCancel,
            variant: ParchiButtonVariant.danger,
            icon: const Icon(PhosphorIconsRegular.xCircle),
            expand: true,
            onPressed: _confirm,
          ),
          const SizedBox(height: AppSpace.s8),
          ParchiButton(
            label: l10n.orderKeep,
            variant: ParchiButtonVariant.text,
            expand: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
