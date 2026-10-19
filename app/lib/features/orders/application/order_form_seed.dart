import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/models/business.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/order.dart';

/// Which form to open: an existing order, or a new one (optionally for a
/// customer, from `/orders/new?customerId=`).
typedef OrderFormKey = ({String? orderId, String? customerId});

/// Everything the form starts from. `missing` when the `orderId`
/// points at nothing.
typedef OrderFormSeed = ({
  Order? order,
  List<OrderItem> items,
  Customer? customer,
  Business? business,
  bool missing,
});

/// Read once per visit (auto-disposed): the form owns its state after that.
final FutureProviderFamily<OrderFormSeed, OrderFormKey> orderFormSeedProvider =
    FutureProvider.autoDispose.family<OrderFormSeed, OrderFormKey>((
      ref,
      key,
    ) async {
      final business = await ref.watch(currentBusinessProvider.future);
      final customers = ref.watch(customerRepositoryProvider);
      final order = key.orderId == null
          ? null
          : await ref.watch(orderRepositoryProvider).getById(key.orderId!);
      final customerId = order?.customerId ?? key.customerId;
      return (
        order: order,
        items: order == null
            ? const <OrderItem>[]
            : await ref.watch(orderItemRepositoryProvider).forOrder(order.id),
        customer: customerId == null
            ? null
            : await customers.getById(customerId),
        business: business,
        missing: key.orderId != null && order == null,
      );
    });
