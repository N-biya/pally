import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/constants.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/features/reminders/reminder_settings.dart';
import 'package:parchi/features/reminders/reminder_settings_controller.dart';
import 'package:parchi/features/reminders/reminders_setup.dart';
import 'package:timezone/timezone.dart' as tz;

/// Hours-before choices for the pre-window reminder (PRD REM-3).
const preWindowHourChoices = [1, 2, 3, 4];

/// `/settings/reminders` (SET-04, PRD SET-5): summary times and on/off
/// for each reminder kind. Changes save at once and rebook.
class ReminderSettingsScreen extends ConsumerWidget {
  const ReminderSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final s = ref.watch(reminderSettingsProvider);
    final muted = context.tokens.inkMuted;

    void save(ReminderSettings next, {bool turnedOn = false}) {
      unawaited(ref.read(reminderSettingsProvider.notifier).set(next));
      if (turnedOn) unawaited(askNotificationPermissionOnce(ref));
    }

    Future<void> pickTime(int minutes, void Function(int) onPicked) async {
      final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      );
      if (t != null) onPicked(t.hour * 60 + t.minute);
    }

    String around(int minutes) => l10n.remindAround(
      formatTime(
        tz.TZDateTime(tz.getLocation(businessTimeZone), 2000, 1, 1, 0, minutes),
        l10n.localeName,
      ),
    );

    Widget timeRow(int minutes, void Function(int) onPicked) => ListTile(
      contentPadding: const EdgeInsetsDirectional.only(
        start: AppSpace.screen + AppSpace.s16,
        end: AppSpace.screen,
      ),
      title: Text(around(minutes), style: context.type.bodyM),
      onTap: () => pickTime(minutes, onPicked),
    );

    Widget toggle(
      String title,
      String help, {
      required bool value,
      required ReminderSettings Function({required bool on}) next,
    }) => SwitchListTile(
      title: Text(title),
      subtitle: Text(help),
      value: value,
      onChanged: (v) => save(next(on: v), turnedOn: v),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsReminders)),
      body: ListView(
        padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s32),
        children: [
          toggle(
            l10n.remindMorning,
            l10n.remindMorningHelp,
            value: s.morningOn,
            next: ({required on}) => s.copyWith(morningOn: on),
          ),
          if (s.morningOn)
            timeRow(
              s.morningMinutes,
              (m) => save(s.copyWith(morningMinutes: m)),
            ),
          toggle(
            l10n.remindEvening,
            l10n.remindEveningHelp,
            value: s.eveningOn,
            next: ({required on}) => s.copyWith(eveningOn: on),
          ),
          if (s.eveningOn)
            timeRow(
              s.eveningMinutes,
              (m) => save(s.copyWith(eveningMinutes: m)),
            ),
          toggle(
            l10n.remindPreWindow,
            l10n.remindPreWindowHelp,
            value: s.preWindowOn,
            next: ({required on}) => s.copyWith(preWindowOn: on),
          ),
          if (s.preWindowOn)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpace.screen + AppSpace.s16,
                end: AppSpace.screen,
              ),
              child: Wrap(
                spacing: AppSpace.s8,
                runSpacing: AppSpace.s8,
                children: [
                  for (final h in preWindowHourChoices)
                    ChoiceChip(
                      label: Text(l10n.remindHoursBefore(h)),
                      selected: s.preWindowHours == h,
                      onSelected: (_) => save(s.copyWith(preWindowHours: h)),
                    ),
                ],
              ),
            ),
          toggle(
            l10n.remindCapture,
            l10n.remindCaptureHelp,
            value: s.captureOn,
            next: ({required on}) => s.copyWith(captureOn: on),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.all(AppSpace.screen),
            child: Text(
              l10n.remindTimingNote,
              style: context.type.bodyM.copyWith(color: muted),
            ),
          ),
        ],
      ),
    );
  }
}
