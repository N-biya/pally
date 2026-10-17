import 'package:flutter/painting.dart';

/// WCAG 2.x contrast ratio between two opaque colours, from 1 to 21.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final (hi, lo) = la > lb ? (la, lb) : (lb, la);
  return (hi + 0.05) / (lo + 0.05);
}

/// WCAG AA minimums: 4.5:1 for body text, 3:1 for large (≥ 18 sp bold).
const double aaBody = 4.5;
const double aaLarge = 3;

bool meetsAA(Color foreground, Color background, {bool largeText = false}) =>
    contrastRatio(foreground, background) >= (largeText ? aaLarge : aaBody);

/// Text/background token pairs that must pass AA in every theme
/// (FE §2.1), as `(foreground, background, minimum)` token names.
///
/// `inkFaint` (placeholders, disabled text) is held to 3:1 rather than 4.5:1;
/// it must never be used for text that has to be read (e.g. CANCELLED stamps
/// use `inkMuted`).
const List<(String, String, double)> contrastPairs = [
  ('inkFaint', 'paper', aaLarge),
  ('inkFaint', 'paperRaised', aaLarge),
  ('inkFaint', 'paperSunken', aaLarge),
  ('ink', 'paper', aaBody),
  ('ink', 'paperRaised', aaBody),
  ('ink', 'paperSunken', aaBody),
  ('inkMuted', 'paper', aaBody),
  ('inkMuted', 'paperRaised', aaBody),
  ('inkMuted', 'paperSunken', aaBody),
  ('onBrand', 'brand', aaBody),
  ('brand', 'paper', aaBody),
  ('brand', 'paperRaised', aaBody),
  ('onStamp', 'stamp', aaBody),
  ('stamp', 'paper', aaBody),
  ('stamp', 'paperRaised', aaBody),
  ('success', 'successSoft', aaBody),
  ('success', 'paperRaised', aaBody),
  ('warning', 'paper', aaBody),
  ('warning', 'paperRaised', aaBody),
  ('onHighlight', 'highlight', aaBody),
  ('danger', 'dangerSoft', aaBody),
  ('danger', 'paper', aaBody),
  ('info', 'paper', aaBody),
  ('info', 'paperRaised', aaBody),
];
