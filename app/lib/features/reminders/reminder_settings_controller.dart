import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/utils/dev_log.dart';
import 'package:parchi/features/reminders/order_reminders.dart';
import 'package:parchi/features/reminders/reminder_settings.dart';
import 'package:parchi/features/reminders/summaries.dart';

/// Rebooks everything a settings change affects: both summaries and the
/// pre-window reminder of every open order from yesterday on.
final reminderRebookProvider = Provider<Future<void> Function()>((ref) {
  return () async {
    try {
      await scheduleSummaries(ref.read(sharedPreferencesProvider));
      final reminders = ref.read(orderRemindersProvider);
      final since = DateTime.now().subtract(const Duration(days: 1));
      final orders = await ref.read(orderRepositoryProvider).getAll();
      for (final o in orders) {
        final d = o.deliveryDate;
        if (d == null || d.isBefore(since)) continue;
        if (o.status == OrderStatus.newOrder ||
            o.status == OrderStatus.confirmed ||
            o.status == OrderStatus.preparing) {
          await reminders.sync(o);
        }
      }
    } on Object catch (e) {
      devLog('Reminder rebook skipped: ${e.runtimeType}');
    }
  };
});

/// Settings → Reminders (SET-04): saves at once and rebooks in the
/// background.
class ReminderSettingsController extends Notifier<ReminderSettings> {
  @override
  ReminderSettings build() =>
      ReminderSettings.fromPrefs(ref.read(sharedPreferencesProvider));

  Future<void> set(ReminderSettings next) async {
    state = next;
    await next.save(ref.read(sharedPreferencesProvider));
    unawaited(ref.read(reminderRebookProvider)());
  }
}

final reminderSettingsProvider =
    NotifierProvider<ReminderSettingsController, ReminderSettings>(
      ReminderSettingsController.new,
    );
