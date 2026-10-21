import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/notifications/notifications.dart';
import 'package:parchi/core/router/app_router.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:parchi/features/reminders/reminder_settings.dart';
import 'package:parchi/features/reminders/summaries.dart';

/// Lives while signed in with a business; watched by the app root
/// (REM-01/02): channels in the app's language, taps open their screen,
/// and the daily summaries are booked.
final remindersSetupProvider = Provider<bool?>((ref) {
  if (ref.watch(appStartProvider) != AppStart.ready) return null;
  final prefs = ref.read(sharedPreferencesProvider);
  final router = ref.read(routerProvider);
  final n = AppNotifications();
  Future<void> setUp() async {
    try {
      await n.init(onTap: router.go);
      await n.createChannels(l10nFromPrefs(prefs));
      final launch = await n.launchRoute();
      if (launch != null) router.go(launch);
      await scheduleSummaries(prefs);
    } on Object catch (e) {
      debugPrint('Reminders setup skipped: ${e.runtimeType}');
    }
  }

  unawaited(setUp());
  return true;
});

/// Asks for POST_NOTIFICATIONS once, in context: after the seller saves an
/// order, when reminders start to matter (ARCH §9).
Future<void> askNotificationPermissionOnce(WidgetRef ref) async {
  try {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getBool(ReminderSettings.permissionAskedKey) ?? false) return;
    await prefs.setBool(ReminderSettings.permissionAskedKey, true);
    await AppNotifications().requestPermission();
  } on Object catch (e) {
    debugPrint('Notification permission skipped: ${e.runtimeType}');
  }
}
