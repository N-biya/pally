import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/features/insights/domain/insights.dart';

/// Horizontal bars, `brand` with the leader in `stamp` (FE §5.16). Plain
/// widgets rather than fl_chart so bars grow from the start edge in Urdu.
class BestSellerBars extends StatelessWidget {
  const BestSellerBars({
    required this.sellers,
    required this.byRevenue,
    super.key,
  });

  /// Already sorted and trimmed.
  final List<BestSeller> sellers;
  final bool byRevenue;

  double _value(BestSeller s) =>
      byRevenue ? s.revenuePaisa.toDouble() : s.quantity;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final max = sellers.map(_value).fold<double>(0, (a, b) => a > b ? a : b);
    return Column(
      children: [
        for (final (i, s) in sellers.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        [s.name, ?s.variantName].join(' · '),
                        style: context.type.bodyM,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Ltr(
                      child: Text(
                        byRevenue
                            ? formatMoney(s.revenuePaisa)
                            : NumberFormat.decimalPattern(
                                'en',
                              ).format(s.quantity),
                        style: context.type.numS.copyWith(color: t.inkMuted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.s4),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: max == 0 ? 0 : _value(s) / max,
                    child: Container(
                      height: AppSpace.s8,
                      decoration: BoxDecoration(
                        color: i == 0 ? t.stamp : t.brand,
                        borderRadius: BorderRadius.circular(AppRadius.chip),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Seven vertical bars Monday → Sunday; mirrored in RTL so the week reads
/// from the start edge.
class BusiestDaysChart extends StatelessWidget {
  const BusiestDaysChart({required this.counts, super.key});

  /// Monday (0) → Sunday (6).
  final List<int> counts;

  static const double height = 160;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final locale = context.l10n.localeName;
    final days = rtl ? [6, 5, 4, 3, 2, 1, 0] : [0, 1, 2, 3, 4, 5, 6];
    final busiest = counts.fold(0, (a, b) => a > b ? a : b);
    // Any Monday works for the weekday names.
    String dayName(int i) =>
        DateFormat.E(locale).format(DateTime.utc(2026, 10, 19 + i));

    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: busiest == 0 ? 1 : busiest.toDouble(),
          barTouchData: const BarTouchData(enabled: false),
          gridData: const FlGridData(show: false),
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
                    dayName(days[x.toInt()]),
                    style: context.type.caption.copyWith(color: t.inkMuted),
                  ),
                ),
              ),
            ),
          ),
          barGroups: [
            for (final (x, d) in days.indexed)
              BarChartGroupData(
                x: x,
                barRods: [
                  BarChartRodData(
                    toY: counts[d].toDouble(),
                    width: AppSpace.s20,
                    color: counts[d] == busiest && busiest > 0
                        ? t.stamp
                        : t.brand,
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
