import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:parchi/core/l10n/generated/app_localizations.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

/// Notification channels (REM-01, ARCH §9).
enum NotifyChannel {
  summaries('summaries'),
  orderReminders('order_reminders'),
  capture('capture')
  ;

  const NotifyChannel(this.id);
  final String id;

  String label(AppLocalizations l10n) => switch (this) {
    summaries => l10n.notifyChannelSummaries,
    orderReminders => l10n.notifyChannelReminders,
    capture => l10n.notifyChannelCapture,
  };
}

/// Fixed notification ids; order reminders use [orderReminderBase] + the
/// order number.
abstract final class NotifyIds {
  static const morning = 4101;
  static const evening = 4102;
  static const draftsReady = 4201;
  static const draftsFailed = 4202;
  static const orderReminderBase = 100000;
  static const requestBase = 200000;
}

/// The app's language from prefs, for background isolates without a
/// widget tree.
AppLocalizations l10nFromPrefs(SharedPreferences prefs) =>
    lookupAppLocalizations(
      Locale(prefs.getString(LocaleController.key) == 'urdu' ? 'ur' : 'en'),
    );

/// Local notifications. The payload is a router location, opened on tap.
/// Never put message text, phone numbers or addresses in a notification
/// payload (SEC §8); titles and bodies hold counts and order numbers.
class AppNotifications {
  AppNotifications([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  /// [onTap] gets the tapped notification's route (app in memory).
  Future<void> init({ValueChanged<String>? onTap}) => _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@drawable/ic_notification'),
    ),
    onDidReceiveNotificationResponse: (r) {
      final route = r.payload;
      if (route != null && route.startsWith('/')) onTap?.call(route);
    },
  );

  /// The route of the notification that cold-started the app, if any.
  Future<String?> launchRoute() async {
    final d = await _plugin.getNotificationAppLaunchDetails();
    if (d == null || !d.didNotificationLaunchApp) return null;
    final route = d.notificationResponse?.payload;
    return route != null && route.startsWith('/') ? route : null;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Creates (or renames, after a language change) the three channels.
  Future<void> createChannels(AppLocalizations l10n) async {
    for (final c in NotifyChannel.values) {
      await _android?.createNotificationChannel(
        AndroidNotificationChannel(c.id, c.label(l10n)),
      );
    }
  }

  /// Android 13+ POST_NOTIFICATIONS. Asked in context, not at start.
  Future<bool> requestPermission() async =>
      await _android?.requestNotificationsPermission() ?? true;

  NotificationDetails _details(NotifyChannel c, AppLocalizations l10n) =>
      NotificationDetails(
        android: AndroidNotificationDetails(c.id, c.label(l10n)),
      );

  Future<void> show({
    required int id,
    required NotifyChannel channel,
    required AppLocalizations l10n,
    required String title,
    required String body,
    String? route,
  }) => _plugin.show(
    id: id,
    title: title,
    body: body,
    notificationDetails: _details(channel, l10n),
    payload: route,
  );

  /// Inexact on purpose: no SCHEDULE_EXACT_ALARM (ARCH §9).
  Future<void> schedule({
    required int id,
    required tz.TZDateTime at,
    required NotifyChannel channel,
    required AppLocalizations l10n,
    required String title,
    required String body,
    String? route,
  }) => _plugin.zonedSchedule(
    id: id,
    title: title,
    body: body,
    scheduledDate: at,
    notificationDetails: _details(channel, l10n),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    payload: route,
  );

  Future<void> cancel(int id) => _plugin.cancel(id: id);
}
