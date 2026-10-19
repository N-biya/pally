import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';

/// The fulfilment path (PRD ORD-2), in order.
const List<OrderStatus> orderFlow = [
  OrderStatus.newOrder,
  OrderStatus.confirmed,
  OrderStatus.preparing,
  OrderStatus.ready,
  OrderStatus.outForDelivery,
  OrderStatus.delivered,
];

enum TransitionError {
  /// Same status as now.
  noChange,

  /// More than one step backwards.
  tooFarBack,

  /// Cancelled orders can't move; delivered orders can't be cancelled.
  closed,

  /// Cancelling needs a reason.
  reasonRequired,
}

class TransitionException implements Exception {
  const TransitionException(this.error);
  final TransitionError error;
  @override
  String toString() => 'TransitionException(${error.name})';
}

/// Status rules (ORD-01): forward any number of steps, back one step,
/// cancel with a reason. Timestamps follow the status.
abstract final class OrderStatusFlow {
  /// The next step on the path, or null at the end / when cancelled.
  static OrderStatus? next(OrderStatus s) {
    final i = orderFlow.indexOf(s);
    return i < 0 || i == orderFlow.length - 1 ? null : orderFlow[i + 1];
  }

  /// Pickup orders skip "Out for delivery" when advancing one step.
  static OrderStatus? nextFor(Order o) {
    final n = next(o.status);
    return n == OrderStatus.outForDelivery &&
            o.deliveryType == DeliveryType.pickup
        ? OrderStatus.delivered
        : n;
  }

  static TransitionError? check(
    OrderStatus from,
    OrderStatus to, {
    String? reason,
  }) {
    if (from == to) return TransitionError.noChange;
    if (from == OrderStatus.cancelled) return TransitionError.closed;
    if (to == OrderStatus.cancelled) {
      if (from == OrderStatus.delivered) return TransitionError.closed;
      if ((reason?.trim() ?? '').isEmpty) return TransitionError.reasonRequired;
      return null;
    }
    final back = orderFlow.indexOf(from) - orderFlow.indexOf(to);
    return back > 1 ? TransitionError.tooFarBack : null;
  }

  /// Applies a transition, or throws [TransitionException].
  static Order apply(
    Order o,
    OrderStatus to, {
    required DateTime now,
    String? reason,
  }) {
    final error = check(o.status, to, reason: reason);
    if (error != null) throw TransitionException(error);
    final atLeastConfirmed =
        to != OrderStatus.cancelled &&
        orderFlow.indexOf(to) >= orderFlow.indexOf(OrderStatus.confirmed);
    return o.copyWith(
      status: to,
      cancelledReason: to == OrderStatus.cancelled ? reason!.trim() : null,
      confirmedAt: atLeastConfirmed
          ? (o.confirmedAt ?? now)
          : (to == OrderStatus.newOrder ? null : o.confirmedAt),
      deliveredAt: to == OrderStatus.delivered ? now : null,
    );
  }
}
