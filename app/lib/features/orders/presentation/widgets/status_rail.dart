import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:parchi/features/orders/domain/order_status_flow.dart';

/// Horizontal stepper of stamps (FE §5.6): done and current stamps in
/// full ink, the next one as a tappable ghost, later ones faint. Pickup
/// orders skip "Out for delivery".
class StatusRail extends StatelessWidget {
  const StatusRail({required this.order, required this.onAdvance, super.key});

  final Order order;
  final VoidCallback onAdvance;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final steps = [
      for (final s in orderFlow)
        if (!(s == OrderStatus.outForDelivery &&
            order.deliveryType == DeliveryType.pickup))
          s,
    ];
    final current = steps.indexOf(order.status);
    final next = OrderStatusFlow.nextFor(order);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, s) in steps.indexed)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpace.s12),
              child: s == next
                  ? Tooltip(
                      message: l10n.orderMarkAs(s.label(l10n)),
                      child: InkWell(
                        onTap: onAdvance,
                        child: Opacity(
                          opacity: 0.4,
                          child: StatusStamp(s),
                        ),
                      ),
                    )
                  : Opacity(
                      opacity: i <= current ? 1 : 0.15,
                      child: i == current
                          ? StatusStamp(s, pressOnMount: true)
                          : ExcludeSemantics(child: StatusStamp(s)),
                    ),
            ),
        ],
      ),
    );
  }
}
