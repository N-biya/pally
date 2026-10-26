import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/app.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:parchi/core/router/app_router.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:parchi/core/settings/ai_settings.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/presets.dart';
import 'package:parchi/core/theme/theme_controller.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:parchi/features/onboarding/application/onboarding.dart';

import '../../helpers/app_overrides.dart';

void main() {
  late ProviderContainer container;

  Future<void> pumpAt(WidgetTester tester, String path) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      overrides: [
        ...await appOverrides(start: AppStart.needsOnboarding),
        // Start the real onboarding flow state.
        onboardingInProgressProvider.overrideWith(OnboardingInProgress.new),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ParchiApp()),
    );
    container.read(routerProvider).go(path);
    await tester.pumpAndSettle();
  }

  String location() => container.read(routerProvider).state.uri.toString();

  group('step 3: look', () {
    testWidgets('preset swatch re-themes the preview slip at once', (
      tester,
    ) async {
      await pumpAt(tester, Routes.onboardingLook);
      expect(find.byType(ParchiSlip), findsOneWidget);

      await tester.ensureVisible(find.text('Sky Blue'));
      await tester.tap(find.text('Sky Blue'));
      await tester.pumpAndSettle();

      expect(
        container.read(themeControllerProvider).preset,
        ThemePreset.skyBlue,
      );
      final slipTokens = tester.element(find.byType(ParchiSlip)).tokens;
      expect(
        slipTokens.brand,
        ThemePreset.skyBlue.tokens(Brightness.light).brand,
      );
    });

    testWidgets('language and dark mode apply app-wide', (tester) async {
      await pumpAt(tester, Routes.onboardingLook);
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(container.read(themeControllerProvider).mode, ThemeMode.dark);

      await tester.tap(find.text('اردو'));
      await tester.pumpAndSettle();
      expect(container.read(localeControllerProvider), AppLanguage.urdu);
      expect(find.text('اپنی پسند کا بنائیں'), findsOneWidget);
    });

    testWidgets('Next goes to the AI step', (tester) async {
      await pumpAt(tester, Routes.onboardingLook);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(location(), Routes.onboardingAiPrivacy);
    });
  });

  group('step 4: AI privacy', () {
    testWidgets('explains the data use honestly; toggle defaults on and '
        'persists', (tester) async {
      await pumpAt(tester, Routes.onboardingAiPrivacy);
      expect(
        find.textContaining('Phone numbers are removed first'),
        findsOneWidget,
      );
      expect(find.textContaining('CNIC'), findsOneWidget);
      expect(container.read(aiReadingEnabledProvider), isTrue);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(container.read(aiReadingEnabledProvider), isFalse);
    });

    testWidgets('Got it → READY stamp → Go to Today finishes onboarding', (
      tester,
    ) async {
      await pumpAt(tester, Routes.onboardingAiPrivacy);
      container.read(onboardingInProgressProvider.notifier).begin();

      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.byType(StatusStamp), findsOneWidget);
      expect(find.text('READY'), findsOneWidget);

      await tester.tap(find.text('Go to Today'));
      await tester.pumpAndSettle();
      expect(container.read(onboardingInProgressProvider), isFalse);
      expect(container.read(appStartProvider), AppStart.ready);
      // Today opens the first-run tour on top.
      expect(location(), Routes.tutorial);
    });
  });
}
