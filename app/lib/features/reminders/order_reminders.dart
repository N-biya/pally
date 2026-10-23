import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/constants.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/notifications/notifications.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/utils/dev_log.dart';
import 'package:parchi/features/reminders/reminder_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

/// Statuses that still need work before the window (PRD REM-3).
const Set<OrderStatus> _notReady = {
  OrderStatus.newOrder,
  OrderStatus.confirmed,
  OrderStatus.preparing,
};

/// When to remind about [o]: [hours] before its window opens, in
/// Asia/Karachi. Null without a date and window.
tz.TZDateTime? reminderTime(Order o, int hours) {
  final d = o.deliveryDate;
  final start = o.windowStart;
  if (d == null || start == null) return null;
  return tz.TZDateTime(
    tz.getLocation(businessTimeZone),
    d.year,
    d.month,
    d.day,
    0,
    start - hours * 60,
  );
}

/// Books one inexact reminder per order before its window (REM-03); drops
/// it once the order is Ready, Delivered, Cancelled, deleted or moved.
/// Every write re-syncs, so a reschedule replaces the old reminder.
class OrderReminders {
  OrderReminders(this._prefs, {AppNotifications? notifications, this.now})
    : _n = notifications ?? AppNotifications();

  /// Read lazily so a missing prefs override can't break a save.
  final SharedPreferences Function() _prefs;
  final AppNotifications _n;
  final DateTime Function()? now;

  static int idFor(Order o) => NotifyIds.orderReminderBase + o.orderNumber;

  Future<void> sync(Order o) async {
    // Reminders must never break a save.
    try {
      await _n.cancel(idFor(o));
      final s = ReminderSettings.fromPrefs(_prefs());
      final at = reminderTime(o, s.preWindowHours);
      final current = now?.call() ?? DateTime.now();
      if (!s.preWindowOn ||
          o.deletedAt != null ||
          !_notReady.contains(o.status) ||
          at == null ||
          !at.isAfter(current)) {
        return;
      }
      final l10n = l10nFromPrefs(_prefs());
      final day = DateTime(at.year, at.month, at.day);
      await _n.schedule(
        id: idFor(o),
        at: at,
        channel: NotifyChannel.orderReminders,
        l10n: l10n,
        title: l10n.notifyOrderSoonTitle(o.orderNumber),
        body: l10n.notifyOrderSoonBody(
          formatTimeWindow(
            day.add(Duration(minutes: o.windowStart!)),
            o.windowEnd == null
                ? null
                : day.add(Duration(minutes: o.windowEnd!)),
            l10n.localeName,
          ),
        ),
        route: Routes.order(o.id),
      );
    } on Object catch (e) {
      devLog('Order reminder skipped: ${e.runtimeType}');
    }
  }
}

final orderRemindersProvider = Provider<OrderReminders>(
  (ref) => OrderReminders(() => ref.read(sharedPreferencesProvider)),
);
