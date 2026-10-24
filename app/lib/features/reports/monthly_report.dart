import 'dart:io';
import 'dart:ui' as ui;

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
/// bars, top customers and the outstanding list. Urdu is laid out RTL.
///
/// The pdf package can't shape Nastaliq (no OpenType GSUB), so any text
/// with Arabic-script letters is laid out by Flutter's own text engine and
/// embedded as a crisp image ([_shapedText]); Latin text and numbers stay
/// real PDF text in Instrument Sans.
Future<Uint8List> buildMonthlyReportPdf(
  MonthlyReportData d,
  AppLocalizations l10n,
) async {
  final latin = pw.Font.ttf(
    await rootBundle.load('assets/fonts/InstrumentSans.ttf'),
  );
  final rtl = l10n.localeName.startsWith('ur');
  final doc = pw.Document(
    title: l10n.reportTitle,
    theme: pw.ThemeData.withFont(base: latin, bold: latin),
  );
  final i = d.insights;
  Future<pw.Widget> text(String s, {double size = 11}) async =>
      _arabicScript.hasMatch(s)
      ? _shapedText(s, size: size, rtl: true)
      : pw.Text(s, style: pw.TextStyle(fontSize: size));
  Future<pw.Widget> row(String label, String value) async => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(
      children: [
        pw.Expanded(
          child: pw.Align(
            alignment: pw.AlignmentDirectional.centerStart,
            child: await text(label),
          ),
        ),
        pw.Text(value, textDirection: pw.TextDirection.ltr),
      ],
    ),
  );
  Future<pw.Widget> heading(String s) async => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 8),
    child: pw.Align(
      alignment: pw.AlignmentDirectional.centerStart,
      child: await text(s, size: 14),
    ),
  );
  final topSeller = i.bestSellers.fold<double>(
    0,
    (m, s) => s.quantity > m ? s.quantity : m,
  );
  final profit = d.profit.profitPaisa;

  final content = <pw.Widget>[
    pw.Align(
      alignment: pw.AlignmentDirectional.centerStart,
      child: await text(d.businessName, size: 22),
    ),
    pw.Align(
      alignment: pw.AlignmentDirectional.centerStart,
      child: await text(
        l10n.reportFor(DateFormat.yMMMM(l10n.localeName).format(d.month)),
      ),
    ),
    pw.Divider(),
    await row(l10n.insightsRevenue, formatMoney(i.revenuePaisa)),
    await row(l10n.moreExpenses, formatMoney(d.profit.expensesPaisa)),
    await row(
      profit < 0 ? l10n.insightsLoss : l10n.insightsProfitLine,
      formatMoney(profit),
    ),
    await row(l10n.insightsOrders, '${i.orderCount}'),
    await row(l10n.insightsAverageOrder, formatMoney(i.averageOrderPaisa)),
    await row(l10n.insightsOutstanding, formatMoney(i.outstandingPaisa)),
    if (i.bestSellers.isNotEmpty) ...[
      await heading(l10n.insightsBestSellers),
      for (final s in i.bestSellers.take(8))
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Row(
            children: [
              pw.SizedBox(
                width: 150,
                child: pw.Align(
                  alignment: pw.AlignmentDirectional.centerStart,
                  child: await text(
                    s.variantName == null
                        ? s.name
                        : '${s.name} (${s.variantName})',
                  ),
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
      await heading(l10n.insightsTopCustomers),
      for (final c in i.topCustomers)
        await row(
          '${c.name} · ${l10n.ordersCount(c.orderCount)}',
          formatMoney(c.spentPaisa),
        ),
    ],
    if (d.outstanding.isNotEmpty) ...[
      await heading(l10n.reportOutstanding),
      for (final o in d.outstanding.take(30))
        await row(o.name, formatMoney(o.paisa)),
    ],
  ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      build: (_) => content,
    ),
  );
  return doc.save();
}

final _arabicScript = RegExp('[؀-ۿݐ-ݿﭐ-﷿ﹰ-﻿]');

/// [s] shaped by Flutter (Noto Nastaliq, Latin fallback) and drawn at 4×
/// into a PNG shown at [size] pt.
Future<pw.Widget> _shapedText(
  String s, {
  required double size,
  required bool rtl,
}) async {
  const scale = 4.0;
  final builder =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(
            textDirection: rtl ? ui.TextDirection.rtl : ui.TextDirection.ltr,
            textAlign: ui.TextAlign.left,
            fontFamily: 'NotoNastaliqUrdu',
            fontSize: size * scale,
          ),
        )
        ..pushStyle(
          ui.TextStyle(
            color: const ui.Color.fromARGB(255, 0, 0, 0),
            fontFamilyFallback: const ['InstrumentSans'],
          ),
        )
        ..addText(s);
  final paragraph = builder.build()
    ..layout(const ui.ParagraphConstraints(width: 4000));
  final width = paragraph.longestLine.ceil().clamp(1, 4000);
  final height = paragraph.height.ceil().clamp(1, 4000);
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawParagraph(paragraph, ui.Offset.zero);
  final image = await recorder.endRecording().toImage(width, height);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return pw.Image(
    pw.MemoryImage(png!.buffer.asUint8List()),
    width: width / scale,
    height: height / scale,
  );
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
