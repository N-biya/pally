import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/expense.dart';
import 'package:parchi/features/expenses/data/expense_repository.dart';
import 'package:parchi/features/expenses/domain/expense_totals.dart';
import 'package:parchi/features/expenses/presentation/expenses_screen.dart';

import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

Expense spend(String id, DateTime day, ExpenseCategory c, int rupees) =>
    fullExpense().copyWith(
      id: id,
      date: day,
      category: c,
      amountPaisa: rupees * 100,
      note: null,
      deletedAt: null,
    );

void main() {
  final all = [
    spend('a', DateTime.utc(2026, 10, 20), ExpenseCategory.ingredients, 3000),
    spend('b', DateTime.utc(2026, 10, 2), ExpenseCategory.packaging, 500),
    spend('c', DateTime.utc(2026, 10), ExpenseCategory.ingredients, 1000),
    spend('d', DateTime.utc(2026, 9, 30), ExpenseCategory.delivery, 250),
  ];

  test('groups by month, newest first, with category totals', () {
    final months = expensesByMonth(all);
    expect(months.map((m) => m.month), [
      DateTime.utc(2026, 10),
      DateTime.utc(2026, 9),
    ]);
    expect(months.first.totalPaisa, 450000);
    expect(months.first.byCategory, {
      ExpenseCategory.ingredients: 400000,
      ExpenseCategory.packaging: 50000,
    });
    expect(months.last.expenses.single.id, 'd');
  });

  test('saving writes the row and its outbox entry', () async {
    final db = inMemoryDatabase();
    addTearDown(db.close);
    await ExpenseRepository(db, businessId: bizId).upsert(all.first);
    expect(await db.select(db.expenses).get(), hasLength(1));
    final out = await db.select(db.outbox).getSingle();
    expect(out.targetTable, 'expenses');
  });

  Future<void> pump(WidgetTester tester, List<Expense> list) => pumpRouted(
    tester,
    const ExpensesScreen(),
    overrides: [expensesProvider.overrideWith((_) => Stream.value(list))],
  ).then((_) {});

  testWidgets('monthly totals and the log', (tester) async {
    await pump(tester, all);
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('Rs 4,500'), findsOneWidget);
    expect(
      find.text('Ingredients Rs 4,000 · Packaging Rs 500'),
      findsOneWidget,
    );
    expect(find.text('September 2026'), findsOneWidget);
  });

  testWidgets('empty state offers to add', (tester) async {
    await pump(tester, const []);
    expect(find.text('No expenses yet'), findsOneWidget);
    expect(find.text('Add expense'), findsNWidgets(2));
    await tester.tap(find.text('Add expense').first);
    await tester.pumpAndSettle();
    expect(find.text('Category'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Enter how much you spent'), findsOneWidget);
  });
}
