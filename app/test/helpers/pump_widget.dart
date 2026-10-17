import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_theme.dart';
import 'package:parchi/core/theme/presets.dart';

/// Pumps [child] inside the real theme and localizations. Pass
/// `settle: false` for endlessly animating widgets (spinners).
Future<void> pumpThemed(
  WidgetTester tester,
  Widget child, {
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.light,
  bool settle = true,
  bool reduceMotion = false,
  double textScale = 1,
}) async {
  final tokens = ThemePreset.fallback.tokens(brightness);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: buildAppTheme(
        tokens,
        brightness,
        languageCode: locale.languageCode,
      ),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduceMotion,
          textScaler: TextScaler.linear(textScale),
        ),
        child: app!,
      ),
      home: Scaffold(body: Center(child: child)),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}
