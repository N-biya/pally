import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/app.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:parchi/core/router/app_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester, [
    Map<String, Object> saved = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(saved);
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ParchiApp()),
    );
    await tester.pumpAndSettle();
    return container;
  }

  TextDirection shellDirection(WidgetTester tester) =>
      Directionality.of(tester.element(find.byType(AppShell)));

  testWidgets('switching to Urdu rebuilds instantly in RTL', (tester) async {
    final container = await pump(tester);
    expect(find.text('Today'), findsOneWidget);
    expect(shellDirection(tester), TextDirection.ltr);

    await container
        .read(localeControllerProvider.notifier)
        .set(AppLanguage.urdu);
    await tester.pumpAndSettle();

    expect(find.text('آج'), findsOneWidget);
    expect(find.text('Today'), findsNothing);
    expect(shellDirection(tester), TextDirection.rtl);
  });

  testWidgets('saved language is restored on start', (tester) async {
    await pump(tester, {LocaleController.key: AppLanguage.urdu.name});
    expect(find.text('گاہک'), findsOneWidget);
    expect(shellDirection(tester), TextDirection.rtl);
  });

  testWidgets('unknown saved value falls back to phone language', (
    tester,
  ) async {
    final container = await pump(tester, {LocaleController.key: 'klingon'});
    expect(container.read(localeControllerProvider), AppLanguage.system);
    expect(find.text('Today'), findsOneWidget);
  });
}
