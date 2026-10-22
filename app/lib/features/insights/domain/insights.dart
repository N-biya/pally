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
