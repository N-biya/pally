import 'package:flutter/material.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';

/// Builds [ThemeData] whose [ColorScheme] is mapped from [AppTokens].
///
/// Mapping: ink → primary (main text and primary buttons), brand → secondary,
/// stamp → tertiary (FAB, key CTA), danger → error, paper family → surfaces.
/// Component styling beyond basics lands in DS-06..DS-08.
ThemeData buildAppTheme(
  AppTokens t,
  Brightness brightness, {
  String languageCode = 'en',
}) {
  final type = AppTypography.forLanguage(languageCode, t);
  final scheme = ColorScheme(
    brightness: brightness,
    primary: t.ink,
    onPrimary: t.paperRaised,
    primaryContainer: t.paperSunken,
    onPrimaryContainer: t.ink,
    secondary: t.brand,
    onSecondary: t.onBrand,
    secondaryContainer: t.paperSunken,
    onSecondaryContainer: t.brand,
    tertiary: t.stamp,
    onTertiary: t.onStamp,
    error: t.danger,
    onError: t.paper,
    errorContainer: t.dangerSoft,
    onErrorContainer: t.danger,
    surface: t.paper,
    onSurface: t.ink,
    onSurfaceVariant: t.inkMuted,
    surfaceContainerLowest: t.paperRaised,
    surfaceContainerLow: t.paperRaised,
    surfaceContainer: t.paperRaised,
    surfaceContainerHigh: t.paperSunken,
    surfaceContainerHighest: t.paperSunken,
    outline: t.inkFaint,
    outlineVariant: t.rule,
    shadow: t.ink,
    scrim: t.ink,
    inverseSurface: t.ink,
    onInverseSurface: t.paper,
    inversePrimary: t.paper,
    surfaceTint: t.paper,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    textTheme: type.toTextTheme(),
    fontFamily: languageCode == 'ur' ? AppFonts.urdu : AppFonts.body,
    scaffoldBackgroundColor: t.paper,
    canvasColor: t.paper,
    dividerTheme: DividerThemeData(
      color: t.rule,
      thickness: t.ruleWidth,
      space: t.ruleWidth,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: t.paper,
      foregroundColor: t.ink,
      surfaceTintColor: t.paper,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    bottomAppBarTheme: BottomAppBarThemeData(
      color: t.paperRaised,
      surfaceTintColor: t.paperRaised,
      elevation: 0,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: t.stamp,
      foregroundColor: t.onStamp,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.fab),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: t.paperRaised,
      surfaceTintColor: t.paperRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
    ),
    extensions: [t, type],
  );
}

/// Re-applies typography for [languageCode] (Urdu variant for `ur`).
/// Used in `MaterialApp.builder`, where the resolved locale is known.
ThemeData localizeTheme(ThemeData theme, String languageCode) {
  final wantUrdu = languageCode == 'ur';
  // Only the Urdu variant drops uppercase stamps, so this tells us which
  // variant the theme already carries.
  final isUrdu = !(theme.extension<AppTypography>()?.uppercaseStamps ?? true);
  if (wantUrdu == isUrdu) return theme;
  final t = theme.extension<AppTokens>()!;
  return buildAppTheme(t, theme.brightness, languageCode: languageCode);
}
