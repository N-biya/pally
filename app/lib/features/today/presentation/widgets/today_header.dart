import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/directional_icon.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/today/application/today.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Greeting, the day, one at-a-glance sentence, prep/delivery buttons
/// (FE §5.4).
class TodayHeader extends StatelessWidget {
  const TodayHeader({
    required this.name,
    required this.day,
    required this.glance,
    required this.now,
    super.key,
  });

  final String name;
  final DateTime day;
  final DayGlance glance;
  final DateTime now;

  /// `YYYY-MM-DD` for the prep/delivery routes.
  String get _dayParam =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    // Karachi is UTC+5, no DST.
    final hour = now.toUtc().add(const Duration(hours: 5)).hour;
    final greeting = hour < 12
        ? l10n.todayGreetMorning(name)
        : hour < 17
        ? l10n.todayGreetAfternoon(name)
        : l10n.todayGreetEvening(name);
    final parts = [
      l10n.ordersCount(glance.orders),
      [
        l10n.glanceDeliveries(glance.deliveries),
        if (glance.firstDeliveryAt != null)
          l10n.glanceFirstAt(
            ltrIsolate(
              formatWindowMinutes(
                glance.firstDeliveryAt!,
                null,
                l10n.localeName,
              ),
            ),
          ),
      ].join(', '),
      if (glance.toCollectPaisa > 0)
        l10n.glanceToCollect(ltrIsolate(formatMoney(glance.toCollectPaisa))),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(greeting, style: context.type.titleL),
        Text(
          formatDateLong(day, l10n.localeName),
          style: context.type.bodyM.copyWith(color: t.inkMuted),
        ),
        const SizedBox(height: AppSpace.s16),
        Container(
          width: double.infinity,
          padding: const EdgeInsetsDirectional.all(AppSpace.s16),
          decoration: BoxDecoration(
            color: t.paperRaised,
            border: Border.all(color: t.rule),
            borderRadius: BorderRadius.circular(AppRadius.slip),
          ),
          child: Text(parts.join('  ·  '), style: context.type.numM),
        ),
        const SizedBox(height: AppSpace.s12),
        Row(
          children: [
            Expanded(
              child: ParchiButton(
                label: l10n.todayPrepList,
                variant: ParchiButtonVariant.secondary,
                expand: true,
                icon: const Icon(PhosphorIconsRegular.listChecks),
                onPressed: () =>
                    unawaited(context.push(Routes.prepList(_dayParam))),
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: ParchiButton(
                label: l10n.todayDeliveryList,
                variant: ParchiButtonVariant.secondary,
                expand: true,
                icon: const DirectionalIcon(PhosphorIconsRegular.moped),
                onPressed: () =>
                    unawaited(context.push(Routes.deliveryList(_dayParam))),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
