import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/customers/data/customer_summaries.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';

final StreamProviderFamily<Customer?, String> customerProvider =
    StreamProvider.family<Customer?, String>(
      (ref, id) => ref.watch(customerRepositoryProvider).watchById(id),
    );

final StreamProviderFamily<List<CustomerAddress>, String>
customerAddressesProvider = StreamProvider.family(
  (ref, id) =>
      ref.watch(customerAddressRepositoryProvider).watchForCustomer(id),
);

/// The customer's orders with items and net paid, newest first.
final StreamProviderFamily<List<OrderView>, String> customerOrdersProvider =
    StreamProvider.family((ref, id) {
      final items = ref.watch(orderItemRepositoryProvider);
      final payments = ref.watch(paymentRepositoryProvider);
      return ref
          .watch(orderRepositoryProvider)
          .watchForCustomer(id)
          .asyncMap(
            (orders) => Future.wait([
              for (final o in orders)
                () async {
                  final pays =
                      await (payments.live()
                            ..where((p) => p.orderId.equals(o.id)))
                          .get();
                  return (
                    order: o,
                    items: await items.forOrder(o.id),
                    paidPaisa: paidAmount(pays.map(payments.toDomain)),
                  );
                }(),
            ]),
          );
    });

/// The order "Same as last time" copies (V2-G-01): the newest one that
/// wasn't cancelled. [orders] is newest first.
OrderView? lastOrderOf(List<OrderView> orders) =>
    orders.where((v) => v.order.status != OrderStatus.cancelled).firstOrNull;

/// Khata panel figures (FE §5.14) and the orders still owing (PAY-05).
typedef Khata = ({
  int outstandingPaisa,
  int lifetimePaidPaisa,
  int orderCount,
  List<OrderView> open,
});

/// Balance still owed on [v].
int dueOn(OrderView v) =>
    balance(totalPaisa: v.order.totalPaisa, paidPaisa: v.paidPaisa);

Khata khataFrom(CustomerSummary? s, List<OrderView> orders) => (
  outstandingPaisa: s?.outstandingPaisa ?? 0,
  lifetimePaidPaisa: orders.fold(0, (sum, v) => sum + v.paidPaisa),
  orderCount: s?.orderCount ?? 0,
  // Oldest first: the longest-owed balance is the one to chase.
  open:
      [
        for (final v in orders)
          if (v.order.status != OrderStatus.cancelled && dueOn(v) > 0) v,
      ]..sort(
        (a, b) => (a.order.deliveryDate ?? a.order.createdAt).compareTo(
          b.order.deliveryDate ?? b.order.createdAt,
        ),
      ),
);

final ProviderFamily<CustomerSummary?, String> customerSummaryProvider =
    Provider.family((ref, id) {
      final all = ref.watch(customerSummariesProvider).value ?? const [];
      return all.where((s) => s.customer.id == id).firstOrNull;
    });
