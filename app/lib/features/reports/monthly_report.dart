import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/features/customers/data/customer_summaries.dart';
import 'package:parchi/features/insights/data/insights_queries.dart';
import 'package:parchi/features/insights/domain/insights.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

/// Everything on one monthly report (V2-E-01).
typedef MonthlyReportData = ({
  String businessName,

  /// First day of the month (UTC midnight).
  DateTime month,
  Insights insights,
  MonthProfit profit,

  /// Customers who owe, most owed first.
  List<({String name, int paisa})> outstanding,
});

/// Loads [month]'s figures from the local database.
Future<MonthlyReportData> loadMonthlyReport(
  AppDatabase db, {
  required String businessId,
  required String businessName,
  required DateTime month,
}) async {
  final q = InsightsQueries(db, businessId: businessId);
  final last = DateTime.utc(month.year, month.month + 1, 0);
  final insights = await q.load((from: month, to: last));
  final profit = (await q.loadProfit(last, months: 1)).single;
  final owing = [
    for (final c in await CustomerSummaries(db, businessId: businessId).get())
      if (c.outstandingPaisa > 0)
        (name: c.customer.name, paisa: c.outstandingPaisa),
  ]..sort((a, b) => b.paisa.compareTo(a.paisa));
  return (
    businessName: businessName,
    month: month,
    insights: insights,
    profit: profit,
    outstanding: owing,
  );
}

/// The PDF: business header, ledger summary with profit, best sellers as
/// bars, top customers and the outstanding list. Urdu is laid out RTL with
/// Noto Nastaliq embedded; Latin text uses Instrument Sans.
Future<Uint8List> buildMonthlyReportPdf(
  MonthlyReportData d,
  AppLocalizations l10n,
) async {
  Future<pw.Font> font(String name) async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/$name.ttf'));
  final urdu = await font('NotoNastaliqUrdu');
  final latin = await font('InstrumentSans');
  final rtl = l10n.localeName.startsWith('ur');
  final doc = pw.Document(
    title: l10n.reportTitle,
    theme: pw.ThemeData.withFont(
      base: rtl ? urdu : latin,
      bold: rtl ? urdu : latin,
      fontFallback: [if (rtl) latin else urdu],
    ),
  );
  final i = d.insights;
  pw.Widget row(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(
      children: [
        pw.Expanded(child: pw.Text(label)),
        pw.Text(value, textDirection: pw.TextDirection.ltr),
      ],
    ),
  );
  pw.Widget heading(String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 16, bottom: 6),
    child: pw.Text(text, style: const pw.TextStyle(fontSize: 14)),
  );
  final topSeller = i.bestSellers.fold<double>(
    0,
    (m, s) => s.quantity > m ? s.quantity : m,
  );
  final profit = d.profit.profitPaisa;

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      build: (_) => [
        pw.Text(d.businessName, style: const pw.TextStyle(fontSize: 22)),
        pw.Text(
          l10n.reportFor(DateFormat.yMMMM(l10n.localeName).format(d.month)),
        ),
        pw.Divider(),
        row(l10n.insightsRevenue, formatMoney(i.revenuePaisa)),
        row(l10n.moreExpenses, formatMoney(d.profit.expensesPaisa)),
        row(
          profit < 0 ? l10n.insightsLoss : l10n.insightsProfitLine,
          formatMoney(profit),
        ),
        row(l10n.insightsOrders, '${i.orderCount}'),
        row(l10n.insightsAverageOrder, formatMoney(i.averageOrderPaisa)),
        row(l10n.insightsOutstanding, formatMoney(i.outstandingPaisa)),
        if (i.bestSellers.isNotEmpty) ...[
          heading(l10n.insightsBestSellers),
          for (final s in i.bestSellers.take(8))
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 2),
              child: pw.Row(
                children: [
                  pw.SizedBox(
                    width: 150,
                    child: pw.Text(
                      s.variantName == null
                          ? s.name
                          : '${s.name} (${s.variantName})',
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Align(
                      alignment: pw.AlignmentDirectional.centerStart,
                      child: pw.Container(
                        height: 10,
                        width: 220 * s.quantity / topSeller,
                        color: PdfColors.blueGrey400,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 8),
                  pw.Text(
                    NumberFormat.decimalPattern('en').format(s.quantity),
                    textDirection: pw.TextDirection.ltr,
                  ),
                ],
              ),
            ),
        ],
        if (i.topCustomers.isNotEmpty) ...[
          heading(l10n.insightsTopCustomers),
          for (final c in i.topCustomers)
            row(
              '${c.name} · ${l10n.ordersCount(c.orderCount)}',
              formatMoney(c.spentPaisa),
            ),
        ],
        if (d.outstanding.isNotEmpty) ...[
          heading(l10n.reportOutstanding),
          for (final o in d.outstanding.take(30))
            row(o.name, formatMoney(o.paisa)),
        ],
      ],
    ),
  );
  return doc.save();
}

/// Builds [month]'s report and opens the share sheet (save to Files,
/// WhatsApp, print).
typedef ReportSharer =
    Future<void> Function(DateTime month, AppLocalizations l10n);

final reportSharerProvider = Provider<ReportSharer>(
  (ref) => (month, l10n) async {
    final business = await ref.read(currentBusinessProvider.future);
    final data = await loadMonthlyReport(
      ref.read(appDatabaseProvider),
      businessId: requireBusinessId(ref),
      businessName: business?.name ?? '',
      month: month,
    );
    final bytes = await buildMonthlyReportPdf(data, l10n);
    final dir = Directory(
      p.join((await getTemporaryDirectory()).path, 'exports'),
    );
    await dir.create(recursive: true);
    final file = File(
      p.join(
        dir.path,
        'pally-report-${DateFormat('yyyy-MM').format(month)}.pdf',
      ),
    );
    await file.writeAsBytes(bytes);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: 'application/pdf')]),
    );
  },
);
