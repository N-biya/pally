/// Inclusive range of Karachi calendar days (UTC midnights, like
/// `karachiDay`).
typedef DayRange = ({DateTime from, DateTime to});

enum InsightsPeriod { week, month, custom }

/// This week runs Monday → [today]; this month the 1st → [today].
DayRange rangeFor(InsightsPeriod period, DateTime today, {DayRange? custom}) =>
    switch (period) {
      InsightsPeriod.week => (
        from: today.subtract(Duration(days: today.weekday - 1)),
        to: today,
      ),
      InsightsPeriod.month => (
        from: DateTime.utc(today.year, today.month),
        to: today,
      ),
      InsightsPeriod.custom => custom ?? (from: today, to: today),
    };

typedef BestSeller = ({
  String name,
  String? variantName,
  double quantity,
  int revenuePaisa,
});

typedef TopCustomer = ({
  String customerId,
  String name,
  int orderCount,
  int spentPaisa,
});

/// Everything on the insights screen for one `range` (PRD INS-1…5).
///
/// An order belongs to the day it is due (`delivery_date`), or the Karachi
/// day it was created when it has no date. Cancelled and deleted orders never
/// count.
typedef Insights = ({
  DayRange range,

  /// Σ total of delivered orders.
  int revenuePaisa,

  /// Non-cancelled orders in the range.
  int orderCount,
  int deliveredCount,

  /// Revenue ÷ delivered orders; 0 when nothing was delivered.
  int averageOrderPaisa,

  /// All-time khata across customers (not limited to the range).
  int outstandingPaisa,
  List<BestSeller> bestSellers,
  List<TopCustomer> topCustomers,

  /// Share of customers who ordered in the range and have 2+ orders ever;
  /// null when nobody ordered.
  double? repeatRate,

  /// Order counts Monday (index 0) → Sunday (index 6).
  List<int> ordersByWeekday,
});

/// One month of the profit view (V2-G-03): revenue counts like
/// `Insights.revenuePaisa` (delivered orders by their day); expenses by
/// their day.
typedef MonthProfit = ({DateTime month, int revenuePaisa, int expensesPaisa});

extension MonthProfitMath on MonthProfit {
  int get profitPaisa => revenuePaisa - expensesPaisa;
}

/// The [count] months ending with [today]'s, oldest first (UTC month
/// starts), with nothing missing even when a month had no activity.
List<MonthProfit> profitMonths(
  DateTime today, {
  required Map<String, int> revenue,
  required Map<String, int> expenses,
  int count = 6,
}) => [
  for (var i = count - 1; i >= 0; i--)
    () {
      final m = DateTime.utc(today.year, today.month - i);
      final key = monthKey(m);
      return (
        month: m,
        revenuePaisa: revenue[key] ?? 0,
        expensesPaisa: expenses[key] ?? 0,
      );
    }(),
];

/// `2026-10`, as SQLite's `substr(date, 1, 7)` gives it.
String monthKey(DateTime m) =>
    '${m.year.toString().padLeft(4, '0')}-${m.month.toString().padLeft(2, '0')}';
