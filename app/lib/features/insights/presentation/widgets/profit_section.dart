import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/expenses/presentation/widgets/expense_sheet.dart';
import 'package:parchi/features/insights/data/insights_queries.dart';
import 'package:parchi/features/insights/domain/insights.dart';
import 'package:parchi/features/insights/presentation/widgets/ledger_line.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Profit by month (V2-G-03): revenue − expenses for the last six months,
/// a bar per month and this month's ledger.
class ProfitSection extends ConsumerWidget {
  const ProfitSection({required this.today, super.key});

  /// Karachi day (UTC midnight).
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final months = ref.watch(profitProvider(today)).value;
    if (months == null) return const SizedBox.shrink();
    final current = months.last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          l10n.insightsProfit,
          trailing: ParchiButton(
            variant: ParchiButtonVariant.text,
            label: l10n.moreExpenses,
            onPressed: () => context.push(Routes.expenses),
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        ProfitChart(months: months),
        const SizedBox(height: AppSpace.s12),
        Text(
          DateFormat.yMMMM(l10n.localeName).format(current.month),
          style: context.type.titleM,
        ),
        LedgerLine(
          label: l10n.insightsRevenue,
          value: MoneyText(current.revenuePaisa),
        ),
        LedgerLine(
          label: l10n.moreExpenses,
          value: MoneyText(current.expensesPaisa),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ParchiButton(
            variant: ParchiButtonVariant.text,
            label: l10n.expenseAdd,
            icon: const Icon(PhosphorIconsBold.plus),
            onPressed: () => ExpenseSheet.show(context),
          ),
        ),
        LedgerLine(
          label: current.profitPaisa < 0
              ? l10n.insightsLoss
              : l10n.insightsProfitLine,
          value: MoneyText(
            current.profitPaisa,
            tone: current.profitPaisa < 0 ? MoneyTone.due : MoneyTone.paid,
          ),
        ),
      ],
    );
  }
}

/// A bar per month, oldest at the start edge; losses go below the line in
/// `danger`.
class ProfitChart extends StatelessWidget {
  const ProfitChart({required this.months, super.key});

  /// Oldest first.
  final List<MonthProfit> months;

  static const double height = 160;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final locale = context.l10n.localeName;
    final order = rtl ? months.reversed.toList() : months;
    final values = [for (final m in months) m.profitPaisa / 100];
    final top = values.fold<double>(0, (a, b) => a > b ? a : b);
    final bottom = values.fold<double>(0, (a, b) => a < b ? a : b);

    return Semantics(
      label: context.l10n.insightsProfit,
      child: SizedBox(
        height: height,
        child: BarChart(
          BarChartData(
            maxY: top == 0 && bottom == 0 ? 1 : top,
            minY: bottom,
            barTouchData: const BarTouchData(enabled: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              checkToShowHorizontalLine: (v) => v == 0,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: t.inkMuted, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              topTitles: const AxisTitles(),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: AppSpace.s32,
                  getTitlesWidget: (x, meta) => SideTitleWidget(
                    meta: meta,
                    child: Text(
                      DateFormat.MMM(locale).format(order[x.toInt()].month),
                      style: context.type.caption.copyWith(color: t.inkMuted),
                    ),
                  ),
                ),
              ),
            ),
            barGroups: [
              for (final (x, m) in order.indexed)
                BarChartGroupData(
                  x: x,
                  barRods: [
                    BarChartRodData(
                      toY: m.profitPaisa / 100,
                      width: AppSpace.s20,
                      color: m.profitPaisa < 0 ? t.danger : t.brand,
                      borderRadius: BorderRadius.circular(AppRadius.chip),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
