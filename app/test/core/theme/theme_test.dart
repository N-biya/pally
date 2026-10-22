import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/theme/app_theme.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/presets.dart';
import 'package:parchi/core/theme/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('presets', () {
    test('eight presets, each with light and dark token sets', () {
      expect(ThemePreset.values, hasLength(8));
      for (final preset in ThemePreset.values) {
        final light = preset.tokens(Brightness.light);
        final dark = preset.tokens(Brightness.dark);
        expect(light.colors, hasLength(20), reason: preset.name);
        expect(light.paper, isNot(dark.paper), reason: preset.name);
      }
    });

    test('Peach Cream light matches FE §2.2', () {
      final t = ThemePreset.peachCream.tokens(Brightness.light);
      expect(t.paper, const Color(0xFFFDEEE3));
      expect(t.brandSoft, const Color(0xFFF8CBAA));
      expect(t.brand, const Color(0xFF9A5A2D));
      expect(t.stamp, const Color(0xFFBD430F));
      expect(t.info, const Color(0xFF2E5E7A));
    });

    test('no pure black or pure white backgrounds (FE §1)', () {
      for (final preset in ThemePreset.values) {
        for (final b in Brightness.values) {
          final t = preset.tokens(b);
          for (final bg in [t.paper, t.paperRaised, t.paperSunken]) {
            expect(bg, isNot(const Color(0xFF000000)));
            expect(bg, isNot(const Color(0xFFFFFFFF)));
          }
        }
      }
    });
  });

  test('ColorScheme and extension are mapped from tokens', () {
    final t = ThemePreset.skyBlue.tokens(Brightness.dark);
    final theme = buildAppTheme(t, Brightness.dark);
    expect(theme.extension<AppTokens>(), same(t));
    expect(theme.colorScheme.brightness, Brightness.dark);
    expect(theme.colorScheme.surface, t.paper);
    expect(theme.colorScheme.onSurface, t.ink);
    expect(theme.colorScheme.secondary, t.brand);
    expect(theme.colorScheme.tertiary, t.stamp);
    expect(theme.colorScheme.error, t.danger);
    expect(theme.scaffoldBackgroundColor, t.paper);
  });

  test('tokens lerp between presets', () {
    final a = ThemePreset.peachCream.tokens(Brightness.light);
    final b = ThemePreset.blushPink.tokens(Brightness.light);
    expect(a.lerp(b, 0).brand, a.brand);
    expect(a.lerp(b, 1).brand, b.brand);
  });

  group('ThemeController', () {
    Future<ProviderContainer> containerWith(Map<String, Object> saved) async {
      SharedPreferences.setMockInitialValues(saved);
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('defaults to system mode and Peach Cream', () async {
      final c = await containerWith({});
      expect(c.read(themeControllerProvider), const ThemeSettings());
    });

    test('persists mode and preset across restarts', () async {
      final c = await containerWith({});
      await c.read(themeControllerProvider.notifier).setMode(ThemeMode.dark);
      await c
          .read(themeControllerProvider.notifier)
          .setPreset(ThemePreset.butterYellow);

      final prefs = c.read(sharedPreferencesProvider);
      final restarted = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(restarted.dispose);
      expect(
        restarted.read(themeControllerProvider),
        const ThemeSettings(
          mode: ThemeMode.dark,
          preset: ThemePreset.butterYellow,
        ),
      );
    });

    test('ignores unknown saved values', () async {
      final c = await containerWith({
        ThemeController.modeKey: 'neon',
        ThemeController.presetKey: 'vaporwave',
      });
      expect(c.read(themeControllerProvider), const ThemeSettings());
    });
  });
}
