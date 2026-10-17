/// Order lifecycle (FE §3.2). [dbValue] is the stored/synced string.
enum OrderStatus {
  newOrder('new'),
  confirmed('confirmed'),
  preparing('preparing'),
  ready('ready'),
  outForDelivery('out_for_delivery'),
  delivered('delivered'),
  cancelled('cancelled')
  ;

  const OrderStatus(this.dbValue);

  final String dbValue;
}

/// Derived from total vs. payments received (FE §3.2, PAY tickets).
enum PaymentStatus { unpaid, partial, paid, overpaid }

/// How the order reaches the customer.
enum Fulfilment { delivery, pickup }
