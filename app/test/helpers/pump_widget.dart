import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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

/// Like [pumpThemed] but inside a GoRouter, for screens that navigate.
/// [screen] is at `/`; each path in [stubs] shows a Text with its path.
Future<GoRouter> pumpRouted(
  WidgetTester tester,
  Widget screen, {
  List<String> stubs = const [],
  Locale locale = const Locale('en'),
  List<Override> overrides = const [],
  bool pushed = false,
  bool settle = true,
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) async {
  Future<void> settleOrPump() async {
    if (settle) {
      await tester.pumpAndSettle();
      return;
    }
    // A few short frames: streams emit and transitions finish.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  // pushed: the screen sits on top of a home stub, so it can pop.
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) =>
            pushed ? const Scaffold(body: Text('stub:home')) : screen,
      ),
      if (pushed) GoRoute(path: '/screen', builder: (_, _) => screen),
      for (final path in stubs)
        GoRoute(
          path: path,
          builder: (_, state) => Scaffold(body: Text('stub:${state.uri}')),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        routerConfig: router,
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: buildAppTheme(
          ThemePreset.fallback.tokens(brightness),
          brightness,
          languageCode: locale.languageCode,
        ),
        builder: textScale == 1
            ? null
            : (context, app) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: app!,
              ),
      ),
    ),
  );
  await settleOrPump();
  if (pushed) {
    unawaited(router.push('/screen'));
    await settleOrPump();
  }
  return router;
}
