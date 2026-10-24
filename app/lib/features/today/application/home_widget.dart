import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/notifications/notifications.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:parchi/core/security/app_lock.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/theme_controller.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/today/application/today.dart';

/// What the home screen widget shows (V2-F). Built in Dart so text is
/// translated and money formatted like the app; the Kotlin side only draws.
/// No customer names or addresses ever reach the home screen.
Map<String, Object?> homeWidgetData({
  required List<OrderEntry> entries,
  required DateTime now,
  required AppLocalizations l10n,
  required AppTokens light,
  required AppTokens dark,
  required bool hideMoney,
}) {
  final today = karachiDay(now);
  final day = ordersForDay(entries, today);
  final glance = glanceFor(day);
  final k = now.toUtc().add(const Duration(hours: 5)); // Karachi, no DST
  final nowMinutes = k.hour * 60 + k.minute;
  final upcoming = [
    for (final e in day)
      if (e.order.deliveryType == DeliveryType.delivery &&
          e.order.status != OrderStatus.delivered &&
          e.order.status != OrderStatus.cancelled &&
          e.order.windowStart != null &&
          e.order.windowStart! >= nowMinutes)
        e.order.windowStart!,
  ]..sort();
  final next = upcoming.firstOrNull;

  int argb(Color c) => c.toARGB32();
  Map<String, int> colours(AppTokens t) => {
    'bg': argb(t.paperRaised),
    'ink': argb(t.ink),
    'muted': argb(t.inkMuted),
    'brand': argb(t.brand),
    'onBrand': argb(t.onBrand),
  };

  return {
    // Karachi date the numbers are for; the widget shows "open to refresh"
    // instead of yesterday's figures.
    'day': '${today.year}-${today.month}-${today.day}',
    'title': l10n.widgetTitle,
    'count': '${glance.orders}',
    'countLabel': l10n.widgetOrdersLabel(glance.orders),
    'next': next != null
        ? l10n.widgetNextDelivery(
            formatWindowMinutes(next, null, l10n.localeName),
          )
        : glance.deliveries == 0
        ? l10n.widgetNoDeliveries
        : l10n.widgetDeliveriesLeft(glance.deliveries),
    'collect': hideMoney || glance.toCollectPaisa == 0
        ? null
        : l10n.widgetToCollect(formatMoney(glance.toCollectPaisa)),
    'newOrder': l10n.widgetNewOrder,
    'stale': l10n.widgetStale,
    'rtl': l10n.localeName.startsWith('ur'),
    'light': colours(light),
    'dark': colours(dark),
  };
}

const _channel = MethodChannel('parchi/widget');

Future<void> _push(Map<String, Object?>? data) async {
  try {
    await _channel.invokeMethod<void>(
      data == null ? 'clear' : 'update',
      data,
    );
  } on MissingPluginException {
    // Not Android (tests, desktop).
  }
}

/// Keeps the home screen widget current: after every order/payment change,
/// language or theme change, and when the app lock is turned on or off.
/// Signed out → the widget is cleared. Watched by the app root.
final homeWidgetSyncProvider = Provider<void>((ref) {
  if (ref.watch(appStartProvider) != AppStart.ready) {
    unawaited(_push(null));
    return;
  }
  final entries = ref.watch(orderEntriesProvider).value;
  if (entries == null) return;
  final theme = ref.watch(themeControllerProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  // Rebuild on a language switch; the text itself comes from prefs.
  ref.watch(localeControllerProvider);
  final hideMoney = ref.watch(securitySettingsProvider).appLock;
  unawaited(
    _push(
      homeWidgetData(
        entries: entries,
        now: DateTime.now(),
        l10n: l10nFromPrefs(prefs),
        light: theme.tokens(Brightness.light),
        dark: theme.tokens(Brightness.dark),
        hideMoney: hideMoney,
      ),
    ),
  );
});
