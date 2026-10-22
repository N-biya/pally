import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/models/business.dart';
import 'package:parchi/core/theme/custom_swatches.dart';
import 'package:parchi/core/theme/presets.dart';
import 'package:parchi/core/theme/theme_controller.dart';
import 'package:parchi/features/settings/application/appearance.dart';
import 'package:parchi/features/settings/presentation/appearance_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

void main() {
  final custom = (brand: customSwatches[13], stamp: customSwatches[0]);

  test('settings.theme round-trips, snake_case preset, hex colours', () {
    final s = ThemeSettings(
      mode: ThemeMode.dark,
      preset: ThemePreset.values.last,
      custom: custom,
    );
    final json = themeToSetting(s);
    expect(json['preset'], contains('_'));
    expect(json['customPrimary'], matches(RegExp(r'^#[0-9A-F]{6}$')));
    expect(themeFromSetting(json), s);
    expect(themeFromSetting('junk'), isNull);
  });

  test('custom colours drive the tokens', () {
    final s = ThemeSettings(custom: custom);
    expect(s.customTheme, isNotNull);
    expect(s.tokens(Brightness.light), s.customTheme!.light);
  });

  Future<ProviderContainer> container(Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    final business = fullBusiness().copyWith(
      settings: {
        'theme': {'mode': 'dark', 'preset': 'blush_pink'},
      },
    );
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
        currentBusinessProvider.overrideWith((ref) => Stream.value(business)),
      ],
    );
    addTearDown(c.dispose);
    c.listen(themeAdoptionProvider, (_, _) {});
    await c.read(currentBusinessProvider.future);
    await Future<void>.delayed(Duration.zero);
    return c;
  }

  test('a fresh device adopts the business theme', () async {
    final c = await container({});
    expect(c.read(themeControllerProvider).mode, ThemeMode.dark);
    expect(c.read(themeControllerProvider).preset, ThemePreset.blushPink);
  });

  test('a local choice wins', () async {
    final c = await container({ThemeController.modeKey: 'light'});
    expect(c.read(themeControllerProvider).mode, ThemeMode.light);
  });

  testWidgets('custom: pick a swatch, then reset', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    late ProviderContainer c;
    await pumpRouted(
      tester,
      Consumer(
        builder: (context, ref, _) {
          c = ProviderScope.containerOf(context);
          return const AppearanceScreen();
        },
      ),
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        currentBusinessProvider.overrideWith(
          (ref) => Stream<Business?>.value(null),
        ),
      ],
    );
    await tester.scrollUntilVisible(
      find.text('Custom'),
      200,
      scrollable: find.byType(Scrollable).at(1),
    );
    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('#f4afc0'));
    await tester.pumpAndSettle();
    expect(c.read(themeControllerProvider).custom, isNotNull);
    expect(find.text('Main colour'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Reset to default'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Reset to default'));
    await tester.pumpAndSettle();
    expect(c.read(themeControllerProvider), const ThemeSettings());
    expect(prefs.getStringList(ThemeController.customKey), isNull);
  });
}
