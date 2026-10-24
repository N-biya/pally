import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/expense.dart';

/// One month of the expense log: its first day (UTC midnight), total, per
/// category totals and the expenses themselves (input order kept).
typedef ExpenseMonth = ({
  DateTime month,
  int totalPaisa,
  Map<ExpenseCategory, int> byCategory,
  List<Expense> expenses,
});

/// Groups [expenses] by calendar month, newest month first (V2-G-02).
List<ExpenseMonth> expensesByMonth(Iterable<Expense> expenses) {
  final groups = <DateTime, List<Expense>>{};
  for (final e in expenses) {
    groups
        .putIfAbsent(DateTime.utc(e.date.year, e.date.month), () => [])
        .add(e);
  }
  final months = groups.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final m in months)
      (
        month: m,
        totalPaisa: groups[m]!.fold(0, (sum, e) => sum + e.amountPaisa),
        byCategory: {
          for (final c in ExpenseCategory.values)
            if (groups[m]!.any((e) => e.category == c))
              c: groups[m]!
                  .where((e) => e.category == c)
                  .fold(0, (sum, e) => sum + e.amountPaisa),
        },
        expenses: groups[m]!,
      ),
  ];
}
