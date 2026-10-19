import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';

/// One order, live, from the shared feed; null once deleted.
final ProviderFamily<AsyncValue<OrderEntry?>, String> orderEntryProvider =
    Provider.family(
      (ref, id) => ref
          .watch(orderEntriesProvider)
          .whenData((all) => all.where((e) => e.order.id == id).firstOrNull),
    );

/// The order's payments and refunds, oldest first.
final StreamProviderFamily<List<Payment>, String> orderPaymentsProvider =
    StreamProvider.family((ref, id) {
      final repo = ref.watch(paymentRepositoryProvider);
      return (repo.live()
            ..where((p) => p.orderId.equals(id))
            ..orderBy([(p) => OrderingTerm.asc(p.paidAt)]))
          .watch()
          .map((rows) => rows.map(repo.toDomain).toList());
    });
