import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show Brightness;
import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/contrast.dart';
import 'package:parchi/core/theme/presets.dart';

/// Output of [generateCustomTheme].
class CustomTheme {
  const CustomTheme({
    required this.light,
    required this.dark,
    required this.adjusted,
  });

  final AppTokens light;
  final AppTokens dark;

  /// True when the seller's own colours had to change to stay readable
  /// (FE §2.3: show "Adjusted slightly so text stays readable.").
  final bool adjusted;

  AppTokens tokens(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

/// Builds light + dark token sets from a seller's main ([brand]) and
/// highlight ([stamp]) colours (FE §2.3, ARCH §10).
///
/// Paper and ink are low-chroma tones of the brand hue, so they shift subtly
/// like the presets. Brand and stamp keep their hue and chroma; only their HCT
/// tone moves, darker in light mode and lighter in dark mode, until every
/// pair in [contrastPairs] passes AA. Semantic colours come from the default
/// preset and are re-fitted the same way.
CustomTheme generateCustomTheme({required Color brand, required Color stamp}) {
  final brandHct = Hct.fromInt(brand.toARGB32());
  final stampHct = Hct.fromInt(stamp.toARGB32());

  final light = _build(Brightness.light, brandHct, stampHct, brand, stamp);
  final dark = _build(Brightness.dark, brandHct, stampHct, null, null);
  return CustomTheme(
    light: light,
    dark: dark,
    adjusted: light.brandSoft != brand || light.stamp != stamp,
  );
}

AppTokens _build(
  Brightness b,
  Hct brandHct,
  Hct stampHct,
  Color? brandExact,
  Color? stampExact,
) {
  final isLight = b == Brightness.light;
  // Neutrals: brand hue with just enough chroma to tint, never grey-blue.
  // Light paper carries a visible tint of the main colour (FE §2.2).
  final paperTint = TonalPalette.of(
    brandHct.hue,
    math.min(brandHct.chroma, isLight ? 16 : 8),
  );
  final inkTint = TonalPalette.of(brandHct.hue, math.min(brandHct.chroma, 14));
  Color tone(TonalPalette p, double t) =>
      Color(Hct.from(p.hue, p.chroma, t).toInt());

  final paper = tone(paperTint, isLight ? 95 : 6);
  final paperRaised = tone(paperTint, isLight ? 98 : 10);
  final paperSunken = tone(paperTint, isLight ? 91 : 14);
  final backgrounds = [paper, paperRaised, paperSunken];
  // Text and fills move away from the backgrounds: darker on light paper.
  final away = isLight ? -1 : 1;

  Color fit(Hct start, List<Color> against, {double min = aaBody}) =>
      _fitTone(start, away, against, min);
  Color fitColor(Color c, List<Color> against) =>
      against.every((o) => contrastRatio(c, o) >= aaBody)
      ? c
      : fit(Hct.fromInt(c.toARGB32()), against);

  final ink = fit(
    Hct.from(brandHct.hue, inkTint.chroma, isLight ? 10 : 92),
    backgrounds,
  );
  final inkMuted = fit(
    Hct.from(brandHct.hue, inkTint.chroma, isLight ? 40 : 76),
    backgrounds,
  );
  final inkFaint = fit(
    Hct.from(brandHct.hue, inkTint.chroma, isLight ? 62 : 48),
    backgrounds,
    min: aaLarge,
  );
  final rule = tone(paperTint, isLight ? 85 : 22);
  // The pastel main colour: the seller's pick when it is already light,
  // else its hue lifted to a pastel; a dark container tone in dark mode.
  final brandSoft = isLight && brandExact != null && brandHct.tone >= 75
      ? brandExact
      : tone(
          TonalPalette.of(brandHct.hue, brandHct.chroma),
          isLight ? 82 : 27,
        );

  // "On" colours sit on the opposite end: light text on dark fills in light
  // mode, dark ink on light fills in dark mode.
  final darkInk = tone(inkTint, 10);
  final onFill = isLight ? const Color(0xFFFFFFFF) : darkInk;
  final onBrand = isLight ? tone(paperTint, 99) : darkInk;

  Color fill(Hct hct, Color? exact, double darkTone, Color on) {
    final against = [paper, paperRaised, on];
    if (exact != null) return fitColor(exact, against);
    final start = Hct.from(hct.hue, hct.chroma, math.max(hct.tone, darkTone));
    return fit(start, against);
  }

  final base = ThemePreset.fallback.tokens(b);
  return base.copyWith(
    paper: paper,
    paperRaised: paperRaised,
    paperSunken: paperSunken,
    ink: ink,
    inkMuted: inkMuted,
    inkFaint: inkFaint,
    rule: rule,
    brandSoft: brandSoft,
    // A deeper shade of the main colour for text and icons.
    brand: fill(brandHct, null, 80, onBrand),
    onBrand: onBrand,
    stamp: fill(stampHct, stampExact, 70, onFill),
    onStamp: onFill,
    success: fitColor(base.success, [base.successSoft, paperRaised]),
    warning: fitColor(base.warning, [paper, paperRaised]),
    danger: fitColor(base.danger, [base.dangerSoft, paper]),
    info: fitColor(base.info, [paper, paperRaised]),
  );
}

/// Steps [start]'s tone by [direction] until its contrast against all of
/// [against] is at least [min]. Hue and chroma are kept (gamut permitting).
Color _fitTone(Hct start, int direction, List<Color> against, double min) {
  for (var t = start.tone; t >= 0 && t <= 100; t += direction) {
    final c = Color(Hct.from(start.hue, start.chroma, t).toInt());
    if (against.every((o) => contrastRatio(c, o) >= min)) return c;
  }
  // Pure black/white always passes against the paper family.
  return Color(direction < 0 ? 0xFF000000 : 0xFFFFFFFF);
}
