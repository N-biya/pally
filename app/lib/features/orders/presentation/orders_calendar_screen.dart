import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/directional_icon.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/stamp_dots.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/presentation/widgets/order_slip_tile.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Orders per Karachi day (UTC midnights), cancelled excluded.
Map<DateTime, List<OrderEntry>> entriesByDay(List<OrderEntry> all) {
  final out = <DateTime, List<OrderEntry>>{};
  for (final e in all) {
    final d = e.order.deliveryDate;
    if (d == null || e.order.status == OrderStatus.cancelled) continue;
    (out[karachiDay(d)] ??= []).add(e);
  }
  return out;
}

/// The cells of a month grid: leading blanks (null) so the 1st lands on
/// its weekday given [firstDayOfWeek] (0 = Sunday), then each day.
List<DateTime?> monthCells(DateTime month, int firstDayOfWeek) {
  final first = DateTime.utc(month.year, month.month);
  final days = DateTime.utc(month.year, month.month + 1, 0).day;
  final lead = (first.weekday % 7 - firstDayOfWeek) % 7;
  return [
    for (var i = 0; i < lead; i++) null,
    for (var d = 1; d <= days; d++) DateTime.utc(month.year, month.month, d),
  ];
}

/// `/orders/calendar` (ORD-04, FE §5.5): month grid with stamp dots; tap a
/// day for its slips. The grid follows text direction, so Urdu runs RTL.
class OrdersCalendarScreen extends ConsumerStatefulWidget {
  const OrdersCalendarScreen({super.key, this.now});

  final DateTime? now;

  @override
  ConsumerState<OrdersCalendarScreen> createState() => _State();
}

class _State extends ConsumerState<OrdersCalendarScreen> {
  late final DateTime _today = karachiDay(widget.now ?? DateTime.now());
  late DateTime _month = DateTime.utc(_today.year, _today.month);

  void _shift(int months) => setState(
    () => _month = DateTime.utc(_month.year, _month.month + months),
  );

  Future<void> _openDay(DateTime day) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _DaySheet(day: day, now: widget.now),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    final locale = l10n.localeName;
    final byDay = entriesByDay(ref.watch(orderEntriesProvider).value ?? []);
    final firstDow = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    final weekdays = DateFormat.EEEE(locale).dateSymbols.NARROWWEEKDAYS;
    return Scaffold(
      appBar: AppBar(
        title: Text(DateFormat.yMMMM(locale).format(_month)),
        actions: [
          IconButton(
            tooltip: l10n.calendarPrev,
            icon: const DirectionalIcon(PhosphorIconsRegular.caretLeft),
            onPressed: () => _shift(-1),
          ),
          IconButton(
            tooltip: l10n.calendarNext,
            icon: const DirectionalIcon(PhosphorIconsRegular.caretRight),
            onPressed: () => _shift(1),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: Text(
                      weekdays[(firstDow + i) % 7],
                      style: context.type.caption.copyWith(color: t.inkMuted),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.s8),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final d in monthCells(_month, firstDow))
                if (d == null)
                  const SizedBox.shrink()
                else
                  _DayCell(
                    day: d,
                    count: byDay[d]?.length ?? 0,
                    isToday: d == _today,
                    onTap: () => unawaited(_openDay(d)),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.count,
    required this.isToday,
    required this.onTap,
  });

  final DateTime day;
  final int count;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    return Semantics(
      button: true,
      label:
          '${formatDateLong(day, l10n.localeName)}, ${l10n.ordersCount(count)}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.chip),
        onTap: onTap,
        child: Container(
          margin: const EdgeInsetsDirectional.all(2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.chip),
            border: isToday ? Border.all(color: t.brand, width: 1.5) : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Ltr(child: Text('${day.day}', style: context.type.numS)),
              const SizedBox(height: AppSpace.s4),
              StampDots(count: count, color: t.stamp),
            ],
          ),
        ),
      ),
    );
  }
}

/// Live: swiping a slip here updates it in place.
class _DaySheet extends ConsumerWidget {
  const _DaySheet({required this.day, this.now});

  final DateTime day;
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final entries =
        [
          ...?entriesByDay(ref.watch(orderEntriesProvider).value ?? [])[day],
        ]..sort(
          (a, b) => (a.order.windowStart ?? 1440).compareTo(
            b.order.windowStart ?? 1440,
          ),
        );
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          Text(
            '${relativeDayLabel(day, l10n, now: now)} · '
            '${l10n.ordersCount(entries.length)}',
            style: context.type.titleM,
          ),
          const SizedBox(height: AppSpace.s16),
          if (entries.isEmpty) Text(l10n.calendarDayEmpty),
          for (final e in entries)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                bottom: AppSpace.betweenSlips,
              ),
              child: OrderSlipTile(entry: e, now: now),
            ),
        ],
      ),
    );
  }
}
