import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/router/app_router.dart';
import 'package:parchi/core/theme/app_theme.dart';
import 'package:parchi/core/theme/theme_controller.dart';

/// Root widget. Supported locales land in DS-05; typography already
/// follows the resolved locale via [localizeTheme].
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
      builder: (context, child) => Theme(
        data: localizeTheme(
          Theme.of(context),
          Localizations.localeOf(context).languageCode,
        ),
        child: child!,
      ),
    );
  }
}
