import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';

/// Horizontal strip of the next [days] days (FE §3.5): weekday (or
/// Today/Tomorrow), date number, and order-count dots. The selected day is
/// a `brand` pill. Long-press opens a month calendar.
///
/// Days are Karachi calendar days as UTC midnights (see `karachiDay`).
class DayStrip extends StatelessWidget {
  const DayStrip({
    required this.selected,
    required this.onSelected,
    super.key,
    this.orderCounts = const {},
    this.today,
    this.days = 14,
  });

  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  /// Orders per day, keyed by `karachiDay`.
  final Map<DateTime, int> orderCounts;

  /// Override for tests; defaults to now.
  final DateTime? today;
  final int days;

  static const int maxDots = 4;

  @override
  Widget build(BuildContext context) {
    final start = karachiDay(today ?? DateTime.now());
    final dates = [for (var i = 0; i < days; i++) start.add(Duration(days: i))];
    final picked = karachiDay(selected);

    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.screen,
        ),
        itemCount: dates.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpace.s8),
        itemBuilder: (context, i) => _DayCell(
          day: dates[i],
          index: i,
          count: orderCounts[dates[i]] ?? 0,
          selected: dates[i] == picked,
          onTap: () => onSelected(dates[i]),
          onLongPress: () => unawaited(_pickFromMonth(context, picked, start)),
        ),
      ),
    );
  }

  Future<void> _pickFromMonth(
    BuildContext context,
    DateTime current,
    DateTime start,
  ) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.all(AppSpace.s16),
              child: Text(sheet.l10n.pickDate, style: sheet.type.titleM),
            ),
            CalendarDatePicker(
              initialDate: current,
              firstDate: start.subtract(const Duration(days: 365)),
              lastDate: start.add(const Duration(days: 365)),
              onDateChanged: (d) {
                Navigator.of(sheet).pop();
                onSelected(DateTime.utc(d.year, d.month, d.day));
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.index,
    required this.count,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final DateTime day;
  final int index;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final l10n = context.l10n;
    final label = switch (index) {
      0 => l10n.dayToday,
      1 => l10n.dayTomorrow,
      _ => DateFormat('EEE', l10n.localeName).format(day),
    };
    final fg = selected ? t.onBrand : t.ink;
    final muted = selected ? t.onBrand : t.inkMuted;

    return Semantics(
      button: true,
      selected: selected,
      label:
          '$label, ${formatDateLong(day, l10n.localeName)}, '
          '${l10n.ordersCount(count)}',
      excludeSemantics: true,
      child: Material(
        color: selected ? t.brand : t.paperRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.slip),
          side: selected ? BorderSide.none : BorderSide(color: t.rule),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.slip),
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 60),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpace.s8,
                vertical: AppSpace.s8,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(label, style: type.caption.copyWith(color: muted)),
                  Ltr(
                    child: Text(
                      '${day.day}',
                      style: type.numM.copyWith(color: fg),
                    ),
                  ),
                  const SizedBox(height: AppSpace.s4),
                  _Dots(count: count, color: selected ? t.onBrand : t.stamp),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.color});

  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 6,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count.clamp(0, DayStrip.maxDots); i++)
          Container(
            width: 5,
            height: 5,
            margin: const EdgeInsetsDirectional.symmetric(horizontal: 1),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
      ],
    ),
  );
}
