import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/custom_theme.dart';
import 'package:parchi/core/theme/presets.dart';
import 'package:shared_preferences/shared_preferences.dart';

@immutable
class ThemeSettings {
  const ThemeSettings({
    this.mode = ThemeMode.system,
    this.preset = ThemePreset.fallback,
    this.custom,
  });

  final ThemeMode mode;
  final ThemePreset preset;

  /// Seller's own main + highlight colours; when set they replace [preset].
  final ({Color brand, Color stamp})? custom;

  /// The generated custom theme (cached per colour pair), or null.
  CustomTheme? get customTheme =>
      custom == null ? null : _customCache(custom!.brand, custom!.stamp);

  AppTokens tokens(Brightness b) => customTheme?.tokens(b) ?? preset.tokens(b);

  ThemeSettings copyWith({
    ThemeMode? mode,
    ThemePreset? preset,
    ({Color brand, Color stamp})? Function()? custom,
  }) => ThemeSettings(
    mode: mode ?? this.mode,
    preset: preset ?? this.preset,
    custom: custom == null ? this.custom : custom(),
  );

  @override
  bool operator ==(Object other) =>
      other is ThemeSettings &&
      other.mode == mode &&
      other.preset == preset &&
      other.custom == custom;

  @override
  int get hashCode => Object.hash(mode, preset, custom);
}

/// Generating is ~ms of HCT maths; keep the few recent pairs.
final _customThemes = <(Color, Color), CustomTheme>{};
CustomTheme _customCache(Color brand, Color stamp) {
  if (_customThemes.length > 8) _customThemes.clear();
  return _customThemes.putIfAbsent(
    (brand, stamp),
    () => generateCustomTheme(brand: brand, stamp: stamp),
  );
}

/// `#RRGGBB` ⇄ [Color], as stored in `settings.theme`.
String colorToHex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

Color? colorFromHex(Object? v) {
  if (v is! String) return null;
  final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(v.trim());
  return m == null ? null : Color(0xFF000000 | int.parse(m[1]!, radix: 16));
}

String _snake(String camel) =>
    camel.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

/// `businesses.settings.theme` (ARCH §4.3):
/// `{mode, preset: "chocolate_cherry", customPrimary, customAccent}`.
Map<String, Object?> themeToSetting(ThemeSettings s) => {
  'mode': s.mode.name,
  'preset': _snake(s.preset.name),
  'customPrimary': s.custom == null ? null : colorToHex(s.custom!.brand),
  'customAccent': s.custom == null ? null : colorToHex(s.custom!.stamp),
};

ThemeSettings? themeFromSetting(Object? v) {
  if (v is! Map) return null;
  final brand = colorFromHex(v['customPrimary']);
  final stamp = colorFromHex(v['customAccent']);
  return ThemeSettings(
    mode:
        ThemeMode.values.where((m) => m.name == v['mode']).firstOrNull ??
        ThemeMode.system,
    preset:
        ThemePreset.values
            .where((p) => _snake(p.name) == v['preset'])
            .firstOrNull ??
        ThemePreset.fallback,
    custom: brand == null || stamp == null
        ? null
        : (brand: brand, stamp: stamp),
  );
}

/// Theme mode, preset and custom colours, persisted on this device. The
/// Appearance screen (SET-03) also saves them to `businesses.settings.theme`
/// so other devices adopt them.
class ThemeController extends Notifier<ThemeSettings> {
  static const modeKey = 'theme.mode';
  static const presetKey = 'theme.preset';
  static const customKey = 'theme.custom';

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
      custom: switch (_prefs.getStringList(customKey)) {
        [final b, final s]
            when colorFromHex(b) != null && colorFromHex(s) != null =>
          (brand: colorFromHex(b)!, stamp: colorFromHex(s)!),
        _ => null,
      },
    );
  }

  Future<void> setMode(ThemeMode mode) => apply(state.copyWith(mode: mode));

  /// Picking a preset clears custom colours.
  Future<void> setPreset(ThemePreset preset) =>
      apply(state.copyWith(preset: preset, custom: () => null));

  Future<void> setCustom({required Color brand, required Color stamp}) =>
      apply(state.copyWith(custom: () => (brand: brand, stamp: stamp)));

  Future<void> apply(ThemeSettings next) async {
    state = next;
    await _prefs.setString(modeKey, next.mode.name);
    await _prefs.setString(presetKey, next.preset.name);
    final custom = next.custom;
    if (custom == null) {
      await _prefs.remove(customKey);
    } else {
      await _prefs.setStringList(customKey, [
        colorToHex(custom.brand),
        colorToHex(custom.stamp),
      ]);
    }
  }
}

final themeControllerProvider =
    NotifierProvider<ThemeController, ThemeSettings>(ThemeController.new);
