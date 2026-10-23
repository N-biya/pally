import 'package:flutter/material.dart';
import 'package:parchi/core/theme/app_tokens.dart';

/// Bundled font families (`assets/fonts/`, declared in pubspec.yaml).
abstract final class AppFonts {
  static const display = 'Fraunces';
  static const body = 'InstrumentSans';
  static const mono = 'IBMPlexMono';
  static const urdu = 'NotoNastaliqUrdu';
}

/// The FE §2.4 type scale as a [ThemeExtension].
///
/// Read with `context.type`. [AppTypography.forLanguage] applies the Urdu
/// adjustments automatically; `app.dart` picks the variant from the locale.
@immutable
class AppTypography extends ThemeExtension<AppTypography> {
  const AppTypography({
    required this.displayL,
    required this.titleL,
    required this.titleM,
    required this.bodyL,
    required this.bodyM,
    required this.label,
    required this.caption,
    required this.numL,
    required this.numM,
    required this.numS,
    required this.stamp,
    required this.uppercaseStamps,
  });

  /// English scale, or the Urdu variant when [languageCode] is `ur`:
  /// Nastaliq for every text role, body roles +1 sp, line height ×1.6,
  /// no letter-spacing or uppercase. Numbers stay in Plex Mono, with Nastaliq
  /// as the fallback for Urdu words on receipt lines.
  factory AppTypography.forLanguage(String languageCode, AppTokens t) {
    final urdu = languageCode == 'ur';

    TextStyle text(
      String family,
      double size,
      double lineHeight,
      int weight, {
      Color? color,
      double letterSpacing = 0,
      bool bodyRole = false,
      bool display = false,
    }) {
      final s = urdu && bodyRole ? size + 1 : size;
      final lh = urdu ? lineHeight * 1.6 : lineHeight;
      return TextStyle(
        fontFamily: urdu ? AppFonts.urdu : family,
        fontSize: s,
        height: lh / s,
        fontWeight: FontWeight.values[weight ~/ 100 - 1],
        letterSpacing: urdu ? 0 : letterSpacing,
        color: color ?? t.ink,
        fontVariations: [
          FontVariation.weight(weight.toDouble()),
          if (display && !urdu) ...[
            FontVariation.opticalSize(s),
            const FontVariation('SOFT', 50),
            const FontVariation('WONK', 0),
          ],
        ],
      );
    }

    // Receipt lines can mix numbers with Urdu words ("3 آرڈر"): Plex Mono
    // has no Urdu glyphs, so they fall back to Nastaliq. Line height stays
    // the receipt's, so number layouts (day strip, totals) don't move.
    TextStyle mono(double size, double lineHeight, int weight) => TextStyle(
      fontFamily: AppFonts.mono,
      fontFamilyFallback: urdu ? const [AppFonts.urdu] : null,
      fontSize: size,
      height: lineHeight / size,
      fontWeight: FontWeight.values[weight ~/ 100 - 1],
      color: t.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return AppTypography(
      displayL: text(AppFonts.display, 34, 40, 600, display: true),
      titleL: text(AppFonts.display, 26, 32, 600, display: true),
      titleM: text(AppFonts.display, 20, 26, 600, display: true),
      bodyL: text(AppFonts.body, 16, 24, 400, bodyRole: true),
      bodyM: text(
        AppFonts.body,
        14,
        20,
        400,
        color: t.inkMuted,
        bodyRole: true,
      ),
      label: text(AppFonts.body, 14, 18, 600, bodyRole: true),
      caption: text(
        AppFonts.body,
        12,
        16,
        500,
        color: t.inkMuted,
        bodyRole: true,
      ),
      numL: mono(24, 28, 600),
      numM: mono(16, 22, 500),
      numS: mono(13, 18, 500),
      stamp: text(AppFonts.body, 11, 14, 700, letterSpacing: 0.8),
      uppercaseStamps: !urdu,
    );
  }

  final TextStyle displayL;
  final TextStyle titleL;
  final TextStyle titleM;
  final TextStyle bodyL;
  final TextStyle bodyM;
  final TextStyle label;
  final TextStyle caption;
  final TextStyle numL;
  final TextStyle numM;
  final TextStyle numS;
  final TextStyle stamp;

  /// English stamps are uppercase; Urdu has no case.
  final bool uppercaseStamps;

  /// Material [TextTheme] mapped from the scale, so stock widgets match.
  TextTheme toTextTheme() => TextTheme(
    displayLarge: displayL,
    displayMedium: displayL,
    displaySmall: displayL,
    headlineLarge: titleL,
    headlineMedium: titleL,
    headlineSmall: titleL,
    titleLarge: titleL,
    titleMedium: titleM,
    titleSmall: label,
    bodyLarge: bodyL,
    bodyMedium: bodyM,
    bodySmall: caption,
    labelLarge: label,
    labelMedium: label,
    labelSmall: caption,
  );

  @override
  AppTypography copyWith({
    TextStyle? displayL,
    TextStyle? titleL,
    TextStyle? titleM,
    TextStyle? bodyL,
    TextStyle? bodyM,
    TextStyle? label,
    TextStyle? caption,
    TextStyle? numL,
    TextStyle? numM,
    TextStyle? numS,
    TextStyle? stamp,
    bool? uppercaseStamps,
  }) => AppTypography(
    displayL: displayL ?? this.displayL,
    titleL: titleL ?? this.titleL,
    titleM: titleM ?? this.titleM,
    bodyL: bodyL ?? this.bodyL,
    bodyM: bodyM ?? this.bodyM,
    label: label ?? this.label,
    caption: caption ?? this.caption,
    numL: numL ?? this.numL,
    numM: numM ?? this.numM,
    numS: numS ?? this.numS,
    stamp: stamp ?? this.stamp,
    uppercaseStamps: uppercaseStamps ?? this.uppercaseStamps,
  );

  @override
  AppTypography lerp(AppTypography? other, double t) {
    if (other == null) return this;
    TextStyle s(TextStyle a, TextStyle b) => TextStyle.lerp(a, b, t)!;
    return AppTypography(
      displayL: s(displayL, other.displayL),
      titleL: s(titleL, other.titleL),
      titleM: s(titleM, other.titleM),
      bodyL: s(bodyL, other.bodyL),
      bodyM: s(bodyM, other.bodyM),
      label: s(label, other.label),
      caption: s(caption, other.caption),
      numL: s(numL, other.numL),
      numM: s(numM, other.numM),
      numS: s(numS, other.numS),
      stamp: s(stamp, other.stamp),
      uppercaseStamps: t < 0.5 ? uppercaseStamps : other.uppercaseStamps,
    );
  }
}

extension AppTypographyX on BuildContext {
  /// The active [AppTypography]; every theme from `buildAppTheme` has one.
  AppTypography get type => Theme.of(this).extension<AppTypography>()!;
}
