import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/mappers/customer_mappers.dart';
import 'package:parchi/core/models/customer.dart';

/// A customers-list row: the customer plus figures computed in SQL.
typedef CustomerSummary = ({
  Customer customer,
  int orderCount,

  /// Khata (DB-04 rule): Σ (total − net paid) over non-cancelled orders.
  int outstandingPaisa,
  DateTime? lastOrderAt,
});

/// Aggregates in Drift SQL rather than Dart loops (ARCH §14). Must match
/// `customerKhata` in core/domain/pricing.dart (a test checks this).
class CustomerSummaries {
  CustomerSummaries(this.db, {required this.businessId});

  final AppDatabase db;
  final String businessId;

  static const _sql = '''
SELECT c.*,
  (SELECT COUNT(*) FROM orders o
     WHERE o.customer_id = c.id AND o.deleted_at IS NULL
       AND o.status != 'cancelled') AS order_count,
  (SELECT COALESCE(SUM(o.total - COALESCE((
       SELECT SUM(CASE WHEN p.kind = 'refund' THEN -p.amount ELSE p.amount END)
       FROM payments p WHERE p.order_id = o.id AND p.deleted_at IS NULL), 0)), 0)
     FROM orders o
     WHERE o.customer_id = c.id AND o.deleted_at IS NULL
       AND o.status != 'cancelled') AS outstanding,
  (SELECT MAX(o.created_at) FROM orders o
     WHERE o.customer_id = c.id AND o.deleted_at IS NULL) AS last_order_at
FROM customers c
WHERE c.business_id = ? AND c.deleted_at IS NULL
''';

  Selectable<CustomerSummary> _query() => db
      .customSelect(
        _sql,
        variables: [Variable(businessId)],
        readsFrom: {db.customers, db.orders, db.payments},
      )
      .map((row) {
        final last = row.readNullable<String>('last_order_at');
        return (
          customer: db.customers.map(row.data).toDomain(),
          orderCount: row.read<int>('order_count'),
          outstandingPaisa: row.read<int>('outstanding'),
          lastOrderAt: last == null ? null : DateTime.parse(last).toUtc(),
        );
      });

  Future<List<CustomerSummary>> get() => _query().get();
  Stream<List<CustomerSummary>> watch() => _query().watch();
}

enum CustomerSort { recent, name, mostDue }

/// Sorts a copy: recent = latest order first (never-ordered last, newest
/// customers first); name A–Z; most due = biggest outstanding first.
List<CustomerSummary> sortCustomers(
  List<CustomerSummary> rows,
  CustomerSort sort,
) {
  int byName(CustomerSummary a, CustomerSummary b) =>
      a.customer.name.toLowerCase().compareTo(b.customer.name.toLowerCase());
  final out = [...rows];
  switch (sort) {
    case CustomerSort.name:
      out.sort(byName);
    case CustomerSort.mostDue:
      out.sort((a, b) {
        final d = b.outstandingPaisa.compareTo(a.outstandingPaisa);
        return d != 0 ? d : byName(a, b);
      });
    case CustomerSort.recent:
      out.sort((a, b) {
        final la = a.lastOrderAt ?? a.customer.createdAt;
        final lb = b.lastOrderAt ?? b.customer.createdAt;
        if (a.lastOrderAt == null && b.lastOrderAt != null) return 1;
        if (b.lastOrderAt == null && a.lastOrderAt != null) return -1;
        return lb.compareTo(la);
      });
  }
  return out;
}

final customerSummariesProvider = StreamProvider<List<CustomerSummary>>(
  (ref) => CustomerSummaries(
    ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
  ).watch(),
);
