import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/router/app_router.dart';
import 'package:parchi/core/theme/app_theme.dart';
import 'package:parchi/core/theme/theme_controller.dart';

/// Root widget. Locales land in DS-05.
class ParchiApp extends ConsumerWidget {
  const ParchiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(themeControllerProvider);
    return MaterialApp.router(
      title: 'Parchi',
      theme: buildAppTheme(
        settings.preset.tokens(Brightness.light),
        Brightness.light,
      ),
      darkTheme: buildAppTheme(
        settings.preset.tokens(Brightness.dark),
        Brightness.dark,
      ),
      themeMode: settings.mode,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
