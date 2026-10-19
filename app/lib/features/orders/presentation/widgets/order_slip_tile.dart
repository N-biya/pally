import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/domain/order_status_flow.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';
import 'package:parchi/features/orders/presentation/widgets/order_actions.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// A compact slip: tap opens, long-press shows quick actions, swipe
/// towards the end advances the status (with Undo) — ORD-03.
class OrderSlipTile extends ConsumerWidget {
  const OrderSlipTile({required this.entry, super.key, this.now});

  final OrderEntry entry;

  /// For overdue checks in tests.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = entry.order;
    final l10n = context.l10n;
    final next = OrderStatusFlow.nextFor(o);
    final slip = ParchiSlip(
      data: slipFromOrder(
        entry.view,
        customerName: entry.customerName,
        place: o.addressText,
        now: now,
      ),
      onTap: () => unawaited(context.push(Routes.order(o.id))),
      onLongPress: () => unawaited(OrderActions.quickActions(context, ref, o)),
    );
    if (next == null) return slip;
    final t = context.tokens;
    return Semantics(
      // Screen readers get the swipe as an explicit action.
      customSemanticsActions: {
        CustomSemanticsAction(label: l10n.orderMarkAs(next.label(l10n))): () =>
            unawaited(OrderActions.advance(context, ref, o)),
      },
      child: Dismissible(
        key: ValueKey('swipe-${o.id}-${o.status.name}'),
        direction: DismissDirection.startToEnd,
        dismissThresholds: const {DismissDirection.startToEnd: 0.35},
        confirmDismiss: (_) async {
          await OrderActions.advance(context, ref, o);
          return false; // the slip stays; its stamp changes
        },
        background: Container(
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.s24,
          ),
          decoration: BoxDecoration(
            color: t.successSoft,
            borderRadius: BorderRadius.circular(AppRadius.slip),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(PhosphorIconsRegular.stamp, color: t.success),
              const SizedBox(width: AppSpace.s8),
              Text(
                next.label(l10n),
                style: context.type.label.copyWith(color: t.success),
              ),
            ],
          ),
        ),
        child: slip,
      ),
    );
  }
}
