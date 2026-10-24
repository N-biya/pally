import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/insights/data/insights_queries.dart';
import 'package:parchi/features/insights/domain/insights.dart';
import 'package:parchi/features/insights/presentation/widgets/insights_charts.dart';
import 'package:parchi/features/insights/presentation/widgets/ledger_line.dart';
import 'package:parchi/features/insights/presentation/widgets/profit_section.dart';
import 'package:parchi/features/reports/monthly_report.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/insights` (INS-02, FE §5.16): a ledger summary for the period, best
/// sellers, busiest days, profit by month (V2-G-03) and top customers.
class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key, this.now});

  /// Fixed clock for tests.
  final DateTime? now;

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  static const _shown = 5;

  InsightsPeriod _period = InsightsPeriod.month;
  DayRange? _custom;
  bool _byRevenue = false;

  DateTime get _today => karachiDay(widget.now ?? DateTime.now());

  Future<void> _pickCustom() async {
    final today = _today;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(today.year, today.month, today.day),
    );
    if (picked == null || !mounted) return;
    DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    setState(() {
      _period = InsightsPeriod.custom;
      _custom = (from: day(picked.start), to: day(picked.end));
    });
  }

  /// Monthly report (V2-E-01): pick one of the last six months, then share.
  Future<void> _report() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final today = _today;
    final month = await showModalBottomSheet<DateTime>(
      context: context,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(l10n.reportPickMonth)),
            for (var i = 0; i < 6; i++)
              () {
                final m = DateTime.utc(today.year, today.month - i);
                return ListTile(
                  title: Text(DateFormat.yMMMM(l10n.localeName).format(m)),
                  onTap: () => Navigator.of(sheet).pop(m),
                );
              }(),
          ],
        ),
      ),
    );
    if (month == null) return;
    try {
      await ref.read(reportSharerProvider)(month, l10n);
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(l10n.reportFailed)));
    }
  }

  String _heading(DayRange range) {
    final l10n = context.l10n;
    return switch (_period) {
      InsightsPeriod.week => l10n.insightsWeek,
      InsightsPeriod.month => l10n.insightsMonthSoFar(
        DateFormat.MMMM(l10n.localeName).format(range.to),
      ),
      InsightsPeriod.custom => l10n.insightsRange(
        formatDate(range.from, l10n.localeName),
        formatDate(range.to, l10n.localeName),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final range = rangeFor(_period, _today, custom: _custom);
    final insights = ref.watch(insightsProvider(range)).value;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.moreInsights),
        actions: [
          IconButton(
            tooltip: l10n.reportTitle,
            icon: const Icon(PhosphorIconsRegular.filePdf),
            onPressed: () => unawaited(_report()),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.screen),
        children: [
          SegmentedButton<InsightsPeriod>(
            segments: [
              ButtonSegment(
                value: InsightsPeriod.week,
                label: Text(l10n.insightsWeek),
              ),
              ButtonSegment(
                value: InsightsPeriod.month,
                label: Text(l10n.insightsMonth),
              ),
              ButtonSegment(
                value: InsightsPeriod.custom,
                label: Text(l10n.insightsCustom),
              ),
            ],
            selected: {_period},
            onSelectionChanged: (s) => s.first == InsightsPeriod.custom
                ? _pickCustom()
                : setState(() => _period = s.first),
          ),
          const SizedBox(height: AppSpace.s24),
          if (insights != null) ..._body(insights),
        ],
      ),
    );
  }

  List<Widget> _body(Insights i) {
    final l10n = context.l10n;
    final type = context.type;
    final count = NumberFormat.decimalPattern('en');
    final sellers = [...i.bestSellers];
    if (_byRevenue) {
      sellers.sort((a, b) => b.revenuePaisa.compareTo(a.revenuePaisa));
    }
    return [
      Text(_heading(i.range), style: type.titleL),
      const SizedBox(height: AppSpace.s8),
      LedgerLine(
        label: l10n.insightsRevenue,
        value: MoneyText(i.revenuePaisa),
      ),
      LedgerLine(
        label: l10n.insightsOrders,
        value: Ltr(child: Text(count.format(i.orderCount))),
      ),
      LedgerLine(
        label: l10n.insightsAverageOrder,
        value: MoneyText(i.averageOrderPaisa),
      ),
      if (i.repeatRate case final rate?)
        LedgerLine(
          label: l10n.insightsRepeatRate,
          value: Ltr(
            child: Text(NumberFormat.percentPattern('en').format(rate)),
          ),
        ),
      LedgerLine(
        label: l10n.insightsOutstanding,
        value: MoneyText(i.outstandingPaisa, tone: MoneyTone.due),
        onTap: () => context.go(Routes.customers),
      ),
      const SizedBox(height: AppSpace.s32),
      ProfitSection(today: _today),
      const SizedBox(height: AppSpace.s32),
      if (i.orderCount == 0)
        EmptyState(
          illustration: const AppIllustration(Illustration.emptyOrders),
          headline: l10n.insightsEmptyTitle,
          message: l10n.insightsEmptyBody,
        )
      else ...[
        if (sellers.isNotEmpty) ...[
          SectionHeader(
            l10n.insightsBestSellers,
            trailing: ParchiButton(
              variant: ParchiButtonVariant.text,
              label: _byRevenue
                  ? l10n.insightsByRevenue
                  : l10n.insightsByQuantity,
              onPressed: () => setState(() => _byRevenue = !_byRevenue),
            ),
          ),
          BestSellerBars(
            sellers: sellers.take(_shown).toList(),
            byRevenue: _byRevenue,
          ),
          const SizedBox(height: AppSpace.s32),
        ],
        SectionHeader(l10n.insightsBusiestDays),
        const SizedBox(height: AppSpace.s12),
        BusiestDaysChart(counts: i.ordersByWeekday),
        const SizedBox(height: AppSpace.s32),
        if (i.topCustomers.isNotEmpty) ...[
          SectionHeader(l10n.insightsTopCustomers),
          for (final c in i.topCustomers)
            InkWell(
              onTap: () => context.push(Routes.customer(c.customerId)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
                child: Row(
                  children: [
                    Expanded(child: Text(c.name, style: type.bodyL)),
                    Text(
                      l10n.ordersCount(c.orderCount),
                      style: type.caption.copyWith(
                        color: context.tokens.inkMuted,
                      ),
                    ),
                    const SizedBox(width: AppSpace.s12),
                    MoneyText(c.spentPaisa),
                  ],
                ),
              ),
            ),
        ],
      ],
    ];
  }
}
