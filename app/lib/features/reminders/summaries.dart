import 'package:parchi/core/config/constants.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/generated/app_localizations.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/notifications/notifications.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/features/reminders/reminder_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';

/// WorkManager tasks for the daily summaries (REM-02, ARCH §9). Each is a
/// one-off task that computes fresh text from Drift when it fires, then
/// books the next day's run.
const morningTask = 'parchi.summary.morning';
const eveningTask = 'parchi.summary.evening';

typedef SummaryOrder = ({Order order, int paidPaisa});
typedef SummaryText = ({String title, String body});

/// The next [minutes]-past-midnight after [now], in [now]'s zone.
tz.TZDateTime nextAt(int minutes, tz.TZDateTime now) {
  final at = tz.TZDateTime(
    now.location,
    now.year,
    now.month,
    now.day,
    minutes ~/ 60,
    minutes % 60,
  );
  return at.isAfter(now)
      ? at
      : tz.TZDateTime(
          now.location,
          now.year,
          now.month,
          now.day + 1,
          minutes ~/ 60,
          minutes % 60,
        );
}

/// "6 orders today · Rs 4,500 to collect". Null on a day off (PRD REM-1).
SummaryText? morningText(List<SummaryOrder> today, AppLocalizations l10n) {
  final open = [
    for (final o in today)
      if (o.order.status != OrderStatus.cancelled) o,
  ];
  if (open.isEmpty) return null;
  final collect = open.fold<int>(
    0,
    (sum, o) =>
        sum + balance(totalPaisa: o.order.totalPaisa, paidPaisa: o.paidPaisa),
  );
  return (
    title: l10n.notifyMorningTitle,
    body: [
      l10n.notifyOrdersToday(open.length),
      if (collect > 0) l10n.notifyToCollect(formatMoney(collect)),
    ].join('  ·  '),
  );
}

/// Tomorrow's orders that still need the seller: not confirmed, or no
/// advance paid (PRD REM-2). Null when there's nothing to chase.
SummaryText? eveningText(List<SummaryOrder> tomorrow, AppLocalizations l10n) {
  final open = [
    for (final o in tomorrow)
      if (o.order.status != OrderStatus.cancelled) o,
  ];
  final unconfirmed = open
      .where((o) => o.order.status == OrderStatus.newOrder)
      .length;
  final noAdvance = open
      .where((o) => o.paidPaisa == 0 && o.order.totalPaisa > 0)
      .length;
  if (unconfirmed == 0 && noAdvance == 0) return null;
  return (
    title: l10n.notifyEveningTitle(open.length),
    body: [
      if (unconfirmed > 0) l10n.notifyUnconfirmed(unconfirmed),
      if (noAdvance > 0) l10n.notifyNoAdvance(noAdvance),
    ].join('  ·  '),
  );
}

/// Live orders delivering on [day] with what's been paid on each.
Future<List<SummaryOrder>> ordersOn(AppDatabase db, DateTime day) async {
  final business = await BusinessRepository(db).local();
  if (business == null) return const [];
  final orders = await OrderRepository(db, businessId: business.id).getAll();
  final payments = await PaymentRepository(
    db,
    businessId: business.id,
  ).getAll();
  final paid = <String, int>{};
  for (final p in payments) {
    paid[p.orderId] = (paid[p.orderId] ?? 0) + p.amountPaisa;
  }
  return [
    for (final o in orders)
      if (o.deliveryDate case final d?
          when d.year == day.year && d.month == day.month && d.day == day.day)
        (order: o, paidPaisa: paid[o.id] ?? 0),
  ];
}

tz.TZDateTime _karachiNow() =>
    tz.TZDateTime.now(tz.getLocation(businessTimeZone));

/// Books (or cancels) both summaries per the settings. `update` keeps a
/// running task alive and replaces a pending one.
Future<void> scheduleSummaries(SharedPreferences prefs) async {
  final s = ReminderSettings.fromPrefs(prefs);
  final now = _karachiNow();
  for (final (task, on, minutes) in [
    (morningTask, s.morningOn, s.morningMinutes),
    (eveningTask, s.eveningOn, s.eveningMinutes),
  ]) {
    if (!on) {
      await Workmanager().cancelByUniqueName(task);
      continue;
    }
    await Workmanager().registerOneOffTask(
      task,
      task,
      initialDelay: nextAt(minutes, now).difference(now),
      existingWorkPolicy: ExistingWorkPolicy.update,
    );
  }
}

/// The summary task body (background isolate).
Future<bool> runSummary(
  String task,
  AppDatabase db,
  SharedPreferences prefs, {
  AppNotifications? notifications,
}) async {
  final s = ReminderSettings.fromPrefs(prefs);
  final morning = task == morningTask;
  if (morning ? s.morningOn : s.eveningOn) {
    final now = _karachiNow();
    final day = morning
        ? now
        : tz.TZDateTime(now.location, now.year, now.month, now.day + 1);
    final orders = await ordersOn(db, day);
    final l10n = l10nFromPrefs(prefs);
    final text = morning
        ? morningText(orders, l10n)
        : eveningText(orders, l10n);
    if (text != null) {
      final n = notifications ?? AppNotifications();
      await n.init();
      await n.show(
        id: morning ? NotifyIds.morning : NotifyIds.evening,
        channel: NotifyChannel.summaries,
        l10n: l10n,
        title: text.title,
        body: text.body,
        route: morning ? Routes.today : Routes.orders,
      );
    }
  }
  await scheduleSummaries(prefs);
  return true;
}
