import 'package:parchi/features/customers/data/customer_summaries.dart';

/// Win-back lists (GROW-03, PRD GROW-3).
enum WinBackSegment { season, regulars, notSeen }

/// Orders it takes to count as a regular.
const regularMinOrders = 3;

/// Days without an order before a customer counts as "not seen".
const notSeenDays = 60;

/// A non-cancelled order's customer and its day (`yyyy-MM-dd`, the
/// delivery date, else the Karachi day it was made).
typedef OrderDay = ({String customerId, String day});

/// Customers in [segment], A–Z. [season] (inclusive `yyyy-MM-dd` bounds)
/// is required for [WinBackSegment.season]; [orderDays] feeds it.
List<CustomerSummary> winBackCustomers(
  WinBackSegment segment,
  List<CustomerSummary> customers, {
  required DateTime now,
  List<OrderDay> orderDays = const [],
  ({String start, String end})? season,
}) {
  final inSeason = season == null
      ? const <String>{}
      : {
          for (final o in orderDays)
            if (o.day.compareTo(season.start) >= 0 &&
                o.day.compareTo(season.end) <= 0)
              o.customerId,
        };
  final out = [
    for (final c in customers)
      if (switch (segment) {
        WinBackSegment.season => inSeason.contains(c.customer.id),
        WinBackSegment.regulars => c.orderCount >= regularMinOrders,
        WinBackSegment.notSeen =>
          c.lastOrderAt != null &&
              now.difference(c.lastOrderAt!).inDays >= notSeenDays,
      })
        c,
  ];
  return out..sort(
    (a, b) =>
        a.customer.name.toLowerCase().compareTo(b.customer.name.toLowerCase()),
  );
}
