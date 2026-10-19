import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';

/// Scrollable chip row: statuses, Unpaid, Delivery, Pickup (FE §5.5).
class OrdersFilterBar extends StatelessWidget {
  const OrdersFilterBar({
    required this.filter,
    required this.onChanged,
    super.key,
    this.statuses = OrderStatus.values,
  });

  final OrdersFilter filter;
  final ValueChanged<OrdersFilter> onChanged;

  /// Status chips to offer (Upcoming hides the closed ones).
  final List<OrderStatus> statuses;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget chip(String label, {required bool on, required VoidCallback tap}) =>
        Padding(
          padding: const EdgeInsetsDirectional.only(end: AppSpace.s8),
          child: FilterChip(
            label: Text(label),
            selected: on,
            onSelected: (_) => tap(),
          ),
        );

    void type(DeliveryType t) =>
        onChanged(filter.copyWith(type: () => filter.type == t ? null : t));

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.screen,
        ),
        children: [
          chip(
            l10n.filterUnpaid,
            on: filter.unpaidOnly,
            tap: () =>
                onChanged(filter.copyWith(unpaidOnly: !filter.unpaidOnly)),
          ),
          chip(
            l10n.orderTypeDelivery,
            on: filter.type == DeliveryType.delivery,
            tap: () => type(DeliveryType.delivery),
          ),
          chip(
            l10n.orderTypePickup,
            on: filter.type == DeliveryType.pickup,
            tap: () => type(DeliveryType.pickup),
          ),
          for (final s in statuses)
            chip(
              s.label(l10n),
              on: filter.statuses.contains(s),
              tap: () => onChanged(
                filter.copyWith(
                  statuses: filter.statuses.contains(s)
                      ? ({...filter.statuses}..remove(s))
                      : {...filter.statuses, s},
                ),
              ),
            ),
        ],
      ),
    );
  }
}
