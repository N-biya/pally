import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show StreamProviderFamily;
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/converters.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/features/customers/data/customer_summaries.dart';
import 'package:parchi/features/insights/domain/insights.dart';

/// Insights aggregates in Drift SQL (ARCH §14), never Dart loops over orders.
class InsightsQueries {
  InsightsQueries(this.db, {required this.businessId});

  final AppDatabase db;
  final String businessId;

  /// Karachi is UTC+5 all year (no DST), so SQLite can shift `created_at`.
  static const _day =
      "COALESCE(o.delivery_date, date(o.created_at, '+5 hours'))";
  static const _live =
      "o.business_id = ?1 AND o.deleted_at IS NULL AND o.status != 'cancelled'";
  static const _inRange = '$_live AND $_day BETWEEN ?2 AND ?3';

  static const _summarySql =
      '''
SELECT COUNT(*) AS orders,
  COALESCE(SUM(CASE WHEN o.status = 'delivered' THEN 1 END), 0) AS delivered,
  COALESCE(SUM(CASE WHEN o.status = 'delivered' THEN o.total END), 0) AS revenue
FROM orders o WHERE $_inRange
''';

  static const _bestSellersSql =
      '''
SELECT MIN(i.item_name) AS name, MAX(i.variant_name) AS variant,
  SUM(i.quantity) AS qty, SUM(i.line_total) AS revenue
FROM order_items i JOIN orders o ON o.id = i.order_id
WHERE i.deleted_at IS NULL AND $_inRange
GROUP BY COALESCE(i.variant_id, i.product_id, lower(i.item_name))
ORDER BY qty DESC, revenue DESC
''';

  static const _topCustomersSql =
      '''
SELECT c.id, c.name, COUNT(*) AS orders, SUM(o.total) AS spent
FROM orders o JOIN customers c ON c.id = o.customer_id
WHERE c.deleted_at IS NULL AND $_inRange
GROUP BY c.id ORDER BY spent DESC, orders DESC LIMIT ?4
''';

  static const _repeatSql =
      '''
SELECT COUNT(*) AS buyers,
  COALESCE(SUM((SELECT COUNT(*) FROM orders o WHERE o.customer_id = b.cid
    AND $_live) >= 2), 0) AS repeaters
FROM (SELECT DISTINCT o.customer_id AS cid FROM orders o
  WHERE o.customer_id IS NOT NULL AND $_inRange) b
''';

  /// `%w` is 0 = Sunday.
  static const _weekdaySql =
      '''
SELECT CAST(strftime('%w', $_day) AS INTEGER) AS dow, COUNT(*) AS orders
FROM orders o WHERE $_inRange GROUP BY dow
''';

  static const _revenueByMonthSql =
      '''
SELECT substr($_day, 1, 7) AS month, SUM(o.total) AS revenue
FROM orders o WHERE $_inRange AND o.status = 'delivered' GROUP BY month
''';

  static const _expensesByMonthSql = '''
SELECT substr(e.date, 1, 7) AS month, SUM(e.amount) AS spent
FROM expenses e
WHERE e.business_id = ?1 AND e.deleted_at IS NULL
  AND e.date BETWEEN ?2 AND ?3
GROUP BY month
''';

  List<Variable<Object>> _vars(DayRange r, [int? limit]) {
    const d = DateOnlyConverter();
    return [
      Variable(businessId),
      Variable(d.toSql(r.from)),
      Variable(d.toSql(r.to)),
      if (limit != null) Variable(limit),
    ];
  }

  Future<List<QueryRow>> _rows(String sql, DayRange r, [int? limit]) =>
      db.customSelect(sql, variables: _vars(r, limit)).get();

  Future<Insights> load(DayRange range, {int topCustomers = 5}) async {
    final summary = (await _rows(_summarySql, range)).single;
    final repeat = (await _rows(_repeatSql, range)).single;
    final customers = await CustomerSummaries(
      db,
      businessId: businessId,
    ).get();

    final byWeekday = List.filled(7, 0);
    for (final r in await _rows(_weekdaySql, range)) {
      byWeekday[(r.read<int>('dow') + 6) % 7] = r.read<int>('orders');
    }

    final revenue = summary.read<int>('revenue');
    final delivered = summary.read<int>('delivered');
    final buyers = repeat.read<int>('buyers');
    return (
      range: range,
      revenuePaisa: revenue,
      orderCount: summary.read<int>('orders'),
      deliveredCount: delivered,
      averageOrderPaisa: delivered == 0 ? 0 : (revenue / delivered).round(),
      outstandingPaisa: customers.fold(
        0,
        (sum, c) => c.outstandingPaisa > 0 ? sum + c.outstandingPaisa : sum,
      ),
      bestSellers: [
        for (final r in await _rows(_bestSellersSql, range))
          (
            name: r.read<String>('name'),
            variantName: r.readNullable<String>('variant'),
            quantity: r.read<double>('qty'),
            revenuePaisa: r.read<int>('revenue'),
          ),
      ],
      topCustomers: [
        for (final r in await _rows(_topCustomersSql, range, topCustomers))
          (
            customerId: r.read<String>('id'),
            name: r.read<String>('name'),
            orderCount: r.read<int>('orders'),
            spentPaisa: r.read<int>('spent'),
          ),
      ],
      repeatRate: buyers == 0 ? null : repeat.read<int>('repeaters') / buyers,
      ordersByWeekday: byWeekday,
    );
  }

  /// Revenue and expenses for the [months] months up to [today]'s
  /// (V2-G-03), oldest first.
  Future<List<MonthProfit>> loadProfit(DateTime today, {int months = 6}) async {
    final range = (
      from: DateTime.utc(today.year, today.month - months + 1),
      to: DateTime.utc(today.year, today.month + 1, 0),
    );
    return profitMonths(
      today,
      count: months,
      revenue: {
        for (final r in await _rows(_revenueByMonthSql, range))
          r.read<String>('month'): r.read<int>('revenue'),
      },
      expenses: {
        for (final r in await _rows(_expensesByMonthSql, range))
          r.read<String>('month'): r.read<int>('spent'),
      },
    );
  }

  /// Re-runs [loadProfit] whenever an order or expense changes.
  Stream<List<MonthProfit>> watchProfit(DateTime today) async* {
    yield await loadProfit(today);
    final changes = db.tableUpdates(
      TableUpdateQuery.onAllTables([db.orders, db.expenses]),
    );
    await for (final _ in changes) {
      yield await loadProfit(today);
    }
  }

  /// Re-runs [load] whenever an order, item, payment or customer changes.
  Stream<Insights> watch(DayRange range) async* {
    yield await load(range);
    final changes = db.tableUpdates(
      TableUpdateQuery.onAllTables([
        db.orders,
        db.orderItems,
        db.payments,
        db.customers,
      ]),
    );
    await for (final _ in changes) {
      yield await load(range);
    }
  }
}

final StreamProviderFamily<Insights, DayRange> insightsProvider =
    StreamProvider.family<Insights, DayRange>(
      (ref, range) => InsightsQueries(
        ref.watch(appDatabaseProvider),
        businessId: requireBusinessId(ref),
      ).watch(range),
    );

/// Keyed by today's Karachi day (UTC midnight).
final StreamProviderFamily<List<MonthProfit>, DateTime> profitProvider =
    StreamProvider.family<List<MonthProfit>, DateTime>(
      (ref, today) => InsightsQueries(
        ref.watch(appDatabaseProvider),
        businessId: requireBusinessId(ref),
      ).watchProfit(today),
    );
