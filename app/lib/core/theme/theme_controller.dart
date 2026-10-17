import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/theme/presets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loaded once in `bootstrap()` and overridden there.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider not overridden'),
);

@immutable
class ThemeSettings {
  const ThemeSettings({
    this.mode = ThemeMode.system,
    this.preset = ThemePreset.fallback,
  });

  final ThemeMode mode;
  final ThemePreset preset;

  @override
  bool operator ==(Object other) =>
      other is ThemeSettings && other.mode == mode && other.preset == preset;

  @override
  int get hashCode => Object.hash(mode, preset);
}

/// Theme mode and preset, persisted on this device.
///
/// SET-03 moves the preset into synced business settings.
class ThemeController extends Notifier<ThemeSettings> {
  static const modeKey = 'theme.mode';
  static const presetKey = 'theme.preset';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  ThemeSettings build() {
    T byName<T extends Enum>(List<T> values, String? name, T fallback) =>
        values.where((v) => v.name == name).firstOrNull ?? fallback;
    return ThemeSettings(
      mode: byName(
        ThemeMode.values,
        _prefs.getString(modeKey),
        ThemeMode.system,
      ),
      preset: byName(
        ThemePreset.values,
        _prefs.getString(presetKey),
        ThemePreset.fallback,
      ),
    );
  }

  Future<void> setMode(ThemeMode mode) async {
    state = ThemeSettings(mode: mode, preset: state.preset);
    await _prefs.setString(modeKey, mode.name);
  }

  Future<void> setPreset(ThemePreset preset) async {
    state = ThemeSettings(mode: state.mode, preset: preset);
    await _prefs.setString(presetKey, preset.name);
  }
}

final themeControllerProvider =
    NotifierProvider<ThemeController, ThemeSettings>(ThemeController.new);
