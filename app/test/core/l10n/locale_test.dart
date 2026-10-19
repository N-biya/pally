import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/app.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:parchi/core/router/app_shell.dart';

import '../../helpers/app_overrides.dart';

/// A bottom-bar label (the Today screen repeats some of them).
Finder tab(String label) => find.descendant(
  of: find.byType(BottomAppBar),
  matching: find.text(label),
);

void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester, [
    Map<String, Object> saved = const {},
  ]) async {
    final container = ProviderContainer(
      overrides: [
        ...await appOverrides(prefs: saved),
        ...fixedDataOverrides(),
      ],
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
    expect(tab('Today'), findsOneWidget);
    expect(shellDirection(tester), TextDirection.ltr);

    await container
        .read(localeControllerProvider.notifier)
        .set(AppLanguage.urdu);
    await tester.pumpAndSettle();

    expect(tab('آج'), findsOneWidget);
    expect(tab('Today'), findsNothing);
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
    expect(tab('Today'), findsOneWidget);
  });
}
