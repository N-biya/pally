import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/expense_mappers.dart';
import 'package:parchi/core/db/mappers/order_mappers.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/insights/domain/insights.dart';
import 'package:parchi/features/reports/monthly_report.dart';

import '../../helpers/sample_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads the month: revenue, expenses, profit', () async {
    final db = inMemoryDatabase();
    addTearDown(db.close);
    await db
        .into(db.orders)
        .insert(
          minimalOrder()
              .copyWith(
                id: 'o1',
                deliveryDate: DateTime.utc(2026, 9, 12),
                status: OrderStatus.delivered,
                totalPaisa: 500000,
              )
              .toRow(),
        );
    await db
        .into(db.expenses)
        .insert(
          fullExpense()
              .copyWith(date: DateTime.utc(2026, 9, 3), deletedAt: null)
              .toRow(),
        );
    final d = await loadMonthlyReport(
      db,
      businessId: bizId,
      businessName: 'Sana Bakes',
      month: DateTime.utc(2026, 9),
    );
    expect(d.insights.revenuePaisa, 500000);
    expect(d.profit.expensesPaisa, fullExpense().amountPaisa);
    expect(d.profit.profitPaisa, 500000 - fullExpense().amountPaisa);
  });

  for (final locale in ['en', 'ur']) {
    test('builds a PDF in $locale', () async {
      final db = inMemoryDatabase();
      addTearDown(db.close);
      final d = await loadMonthlyReport(
        db,
        businessId: bizId,
        businessName: 'Sana Bakes',
        month: DateTime.utc(2026, 9),
      );
      final l10n = await AppLocalizations.delegate.load(Locale(locale));
      final bytes = await buildMonthlyReportPdf(d, l10n);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });
  }
}
