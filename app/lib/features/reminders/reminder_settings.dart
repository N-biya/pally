import 'package:shared_preferences/shared_preferences.dart';

/// Seller reminder settings (PRD REM-1…5). Device-local, like
/// [AiReadingEnabled]: notifications belong to this phone. Edited in
/// Settings → Reminders (SET-04).
class ReminderSettings {
  const ReminderSettings({
    this.morningOn = true,
    this.morningMinutes = 8 * 60,
    this.eveningOn = true,
    this.eveningMinutes = 20 * 60,
    this.preWindowOn = true,
    this.preWindowHours = 2,
    this.captureOn = true,
  });

  factory ReminderSettings.fromPrefs(SharedPreferences p) => ReminderSettings(
    morningOn: p.getBool(_morningOn) ?? true,
    morningMinutes: p.getInt(_morningAt) ?? 8 * 60,
    eveningOn: p.getBool(_eveningOn) ?? true,
    eveningMinutes: p.getInt(_eveningAt) ?? 20 * 60,
    preWindowOn: p.getBool(_preOn) ?? true,
    preWindowHours: p.getInt(_preHours) ?? 2,
    captureOn: p.getBool(_captureOn) ?? true,
  );

  static const _morningOn = 'reminders.morning.on';
  static const _morningAt = 'reminders.morning.minutes';
  static const _eveningOn = 'reminders.evening.on';
  static const _eveningAt = 'reminders.evening.minutes';
  static const _preOn = 'reminders.prewindow.on';
  static const _preHours = 'reminders.prewindow.hours';
  static const _captureOn = 'reminders.capture.on';

  /// Set once the notification permission has been asked for.
  static const permissionAskedKey = 'reminders.permission.asked';

  final bool morningOn;

  /// Minutes since midnight, Asia/Karachi.
  final int morningMinutes;
  final bool eveningOn;
  final int eveningMinutes;
  final bool preWindowOn;
  final int preWindowHours;
  final bool captureOn;

  ReminderSettings copyWith({
    bool? morningOn,
    int? morningMinutes,
    bool? eveningOn,
    int? eveningMinutes,
    bool? preWindowOn,
    int? preWindowHours,
    bool? captureOn,
  }) => ReminderSettings(
    morningOn: morningOn ?? this.morningOn,
    morningMinutes: morningMinutes ?? this.morningMinutes,
    eveningOn: eveningOn ?? this.eveningOn,
    eveningMinutes: eveningMinutes ?? this.eveningMinutes,
    preWindowOn: preWindowOn ?? this.preWindowOn,
    preWindowHours: preWindowHours ?? this.preWindowHours,
    captureOn: captureOn ?? this.captureOn,
  );

  Future<void> save(SharedPreferences p) async {
    await p.setBool(_morningOn, morningOn);
    await p.setInt(_morningAt, morningMinutes);
    await p.setBool(_eveningOn, eveningOn);
    await p.setInt(_eveningAt, eveningMinutes);
    await p.setBool(_preOn, preWindowOn);
    await p.setInt(_preHours, preWindowHours);
    await p.setBool(_captureOn, captureOn);
  }
}
