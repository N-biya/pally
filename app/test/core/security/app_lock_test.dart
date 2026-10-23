import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/security/app_lock.dart';
import 'package:parchi/core/security/app_lock_gate.dart';
import 'package:parchi/core/theme/app_theme.dart';
import 'package:parchi/core/theme/presets.dart';
import 'package:parchi/features/settings/presentation/security_settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth implements DeviceAuth {
  _FakeAuth({this.available = true, this.pass = true});

  bool available;
  bool pass;
  int prompts = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    return pass;
  }
}

Future<SharedPreferences> _prefs({bool lock = false}) async {
  SharedPreferences.setMockInitialValues({
    SecuritySettingsController.lockKey: lock,
  });
  return SharedPreferences.getInstance();
}

Future<void> _pumpApp(
  WidgetTester tester, {
  required SharedPreferences prefs,
  required DeviceAuth auth,
  Widget home = const Scaffold(body: Text('orders')),
  DateTime Function()? clock,
}) async {
  final tokens = ThemePreset.fallback.tokens(Brightness.light);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        deviceAuthProvider.overrideWithValue(auth),
        if (clock != null)
          appLockProvider.overrideWith(() => AppLockController(clock: clock)),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: buildAppTheme(tokens, Brightness.light),
        builder: (context, child) => AppLockGate(child: child!),
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _lifecycle(WidgetTester tester, List<AppLifecycleState> s) async {
  s.forEach(tester.binding.handleAppLifecycleStateChanged);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lock off: the app opens straight in', (tester) async {
    final auth = _FakeAuth();
    await _pumpApp(tester, prefs: await _prefs(), auth: auth);
    expect(find.text('Pally is locked'), findsNothing);
    expect(auth.prompts, 0);
  });

  testWidgets('lock on: opens locked, prompts, unlocks on success', (
    tester,
  ) async {
    final auth = _FakeAuth(pass: false);
    await _pumpApp(tester, prefs: await _prefs(lock: true), auth: auth);
    expect(find.text('Pally is locked'), findsOneWidget);
    expect(auth.prompts, 1); // asked on its own

    auth.pass = true;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Pally is locked'), findsNothing);
    expect(find.text('orders'), findsOneWidget);
  });

  testWidgets('locks again only after 5 minutes in the background', (
    tester,
  ) async {
    var now = DateTime(2026, 10, 24, 9);
    final auth = _FakeAuth();
    await _pumpApp(
      tester,
      prefs: await _prefs(lock: true),
      auth: auth,
      clock: () => now,
    );
    expect(find.text('Pally is locked'), findsNothing); // auto-unlocked

    const away = [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ];
    const back = [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ];
    await _lifecycle(tester, away);
    now = now.add(const Duration(minutes: 4));
    await _lifecycle(tester, back);
    expect(auth.prompts, 1);

    auth.pass = false;
    await _lifecycle(tester, away);
    now = now.add(appLockTimeout);
    await _lifecycle(tester, back);
    expect(find.text('Pally is locked'), findsOneWidget);
    expect(auth.prompts, 2);
  });

  testWidgets('no screen lock left on the phone: lock turns itself off', (
    tester,
  ) async {
    final prefs = await _prefs(lock: true);
    await _pumpApp(tester, prefs: prefs, auth: _FakeAuth(available: false));
    expect(find.text('Pally is locked'), findsNothing);
    expect(prefs.getBool(SecuritySettingsController.lockKey), isFalse);
  });

  group('security settings', () {
    testWidgets('turning the lock on needs a passed check', (tester) async {
      final prefs = await _prefs();
      final auth = _FakeAuth(pass: false);
      await _pumpApp(
        tester,
        prefs: prefs,
        auth: auth,
        home: const SecuritySettingsScreen(),
      );
      await tester.tap(find.text('Lock the app'));
      await tester.pumpAndSettle();
      expect(prefs.getBool(SecuritySettingsController.lockKey), isFalse);

      auth.pass = true;
      await tester.tap(find.text('Lock the app'));
      await tester.pumpAndSettle();
      expect(prefs.getBool(SecuritySettingsController.lockKey), isTrue);
      // Turned on while in use: no lock screen until the next open.
      expect(find.text('Pally is locked'), findsNothing);
    });

    testWidgets('no screen lock on the phone: explains, stays off', (
      tester,
    ) async {
      final prefs = await _prefs();
      await _pumpApp(
        tester,
        prefs: prefs,
        auth: _FakeAuth(available: false),
        home: const SecuritySettingsScreen(),
      );
      await tester.tap(find.text('Lock the app'));
      await tester.pumpAndSettle();
      expect(
        find.text('Set up a screen lock on your phone first.'),
        findsOneWidget,
      );
      expect(prefs.getBool(SecuritySettingsController.lockKey), isFalse);
    });

    testWidgets('screen privacy toggle is saved', (tester) async {
      final prefs = await _prefs();
      await _pumpApp(
        tester,
        prefs: prefs,
        auth: _FakeAuth(),
        home: const SecuritySettingsScreen(),
      );
      await tester.tap(find.text('Hide in recent apps'));
      await tester.pumpAndSettle();
      expect(prefs.getBool(SecuritySettingsController.privacyKey), isTrue);
    });
  });
}
