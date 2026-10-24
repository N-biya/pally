import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/settings/ai_settings.dart';
import 'package:parchi/core/settings/whatsapp_settings.dart';
import 'package:parchi/features/reminders/reminder_settings.dart';
import 'package:parchi/features/reminders/reminder_settings_controller.dart';
import 'package:parchi/features/settings/presentation/privacy_settings_screen.dart';
import 'package:parchi/features/settings/presentation/reminder_settings_screen.dart';
import 'package:parchi/features/settings/presentation/whatsapp_settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_widget.dart';

void main() {
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      // Already asked, so toggling on doesn't call the plugin.
      ReminderSettings.permissionAskedKey: true,
    });
    prefs = await SharedPreferences.getInstance();
  });

  testWidgets('WhatsApp: an app not on the phone is disabled', (tester) async {
    await pumpRouted(
      tester,
      const WhatsAppSettingsScreen(),
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        installedWhatsAppsProvider.overrideWith(
          (ref) async => {WhatsAppApp.whatsapp},
        ),
      ],
    );
    await tester.pumpAndSettle();
    expect(find.text('Not installed on this phone'), findsOneWidget);
    await tester.tap(find.text('WhatsApp Business'));
    await tester.pumpAndSettle();
    expect(prefs.getString(WhatsAppAppSetting.key), isNull);
  });

  testWidgets('WhatsApp: choosing Business saves it', (tester) async {
    await pumpRouted(
      tester,
      const WhatsAppSettingsScreen(),
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        installedWhatsAppsProvider.overrideWith(
          (ref) async => WhatsAppApp.values.toSet(),
        ),
      ],
    );
    await tester.pumpAndSettle();
    expect(find.text('Not installed on this phone'), findsNothing);
    await tester.tap(find.text('WhatsApp Business'));
    await tester.pumpAndSettle();
    expect(prefs.getString(WhatsAppAppSetting.key), 'business');
  });

  testWidgets('Reminders: toggles and hours save and rebook', (tester) async {
    var rebooks = 0;
    await pumpRouted(
      tester,
      const ReminderSettingsScreen(),
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        reminderRebookProvider.overrideWithValue(() async => rebooks++),
      ],
    );
    expect(find.text('Around 8 am'), findsOneWidget);
    await tester.tap(find.text('Morning summary'));
    await tester.pumpAndSettle();
    expect(find.text('Around 8 am'), findsNothing);
    await tester.tap(find.text('3 hours before'));
    await tester.pumpAndSettle();
    final s = ReminderSettings.fromPrefs(prefs);
    expect(s.morningOn, isFalse);
    expect(s.preWindowHours, 3);
    expect(rebooks, 2);
  });

  testWidgets('Reminders: Urdu renders right-to-left', (tester) async {
    await pumpRouted(
      tester,
      const ReminderSettingsScreen(),
      locale: const Locale('ur'),
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        reminderRebookProvider.overrideWithValue(() async {}),
      ],
    );
    expect(find.text('صبح کا خلاصہ'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(SwitchListTile).first)),
      TextDirection.rtl,
    );
  });

  testWidgets('Privacy: explains AI and turns it off', (tester) async {
    await pumpRouted(
      tester,
      const PrivacySettingsScreen(),
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    expect(find.textContaining('Phone numbers are removed'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(prefs.getBool(AiReadingEnabled.key), isFalse);
    expect(find.textContaining('fill them in yourself'), findsOneWidget);
  });

  testWidgets('Privacy: policy link only when hosted, opens it', (
    tester,
  ) async {
    final opened = <Uri>[];
    final overrides = [
      sharedPreferencesProvider.overrideWithValue(prefs),
      contactLauncherProvider.overrideWithValue(
        ContactLauncher(
          open: (u) async {
            opened.add(u);
            return true;
          },
        ),
      ),
    ];
    await pumpRouted(
      tester,
      const PrivacySettingsScreen(),
      overrides: overrides,
    );
    expect(find.text('Privacy policy'), findsNothing);

    await pumpRouted(
      tester,
      const PrivacySettingsScreen(policyUrl: 'https://pally.example/privacy'),
      overrides: overrides,
    );
    await tester.ensureVisible(find.text('Privacy policy'));
    await tester.tap(find.text('Privacy policy'));
    expect(opened.single.toString(), 'https://pally.example/privacy');
  });
}
