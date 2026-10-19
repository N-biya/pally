import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// "Use AI to read orders" (SEC §6), default on. Off → shared messages go
/// straight to the manual form with the raw text visible (CAP tickets).
/// Device-local for now; SET tickets move it into business settings.
class AiReadingEnabled extends Notifier<bool> {
  static const key = 'ai.reading.enabled';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  bool build() => _prefs.getBool(key) ?? true;

  Future<void> set({required bool enabled}) async {
    state = enabled;
    await _prefs.setBool(key, enabled);
  }
}

final aiReadingEnabledProvider = NotifierProvider<AiReadingEnabled, bool>(
  AiReadingEnabled.new,
);
