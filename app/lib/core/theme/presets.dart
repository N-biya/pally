import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show Brightness;
import 'package:parchi/core/theme/app_tokens.dart';

/// Built-in theme presets (FE §2.2). Custom colours arrive in DS-03.
///
/// Semantic colours (success, warning, highlight, danger, info) are shared;
/// paper/ink tones are tinted toward each preset's brand hue. Light-mode stamp
/// colours for Pistachio, Saffron and Rose are darkened from the original
/// brief so text on them passes WCAG AA (FE §2.2 table updated to match).
enum ThemePreset {
  chocolateCherry(
    light: _Base(
      paper: Color(0xFFFBF6EF),
      paperRaised: Color(0xFFFFFDF9),
      paperSunken: Color(0xFFF3EAE0),
      ink: Color(0xFF2B1A14),
      inkMuted: Color(0xFF6E5A50),
      inkFaint: Color(0xFFA4928A),
      rule: Color(0xFFE3D5C6),
      brand: Color(0xFF4A2C21),
      onBrand: Color(0xFFFFF8F1),
      stamp: Color(0xFFC2412D),
      onStamp: Color(0xFFFFFFFF),
    ),
    dark: _Base(
      paper: Color(0xFF17110E),
      paperRaised: Color(0xFF211814),
      paperSunken: Color(0xFF2C211C),
      ink: Color(0xFFF3E9DF),
      inkMuted: Color(0xFFBFAEA2),
      inkFaint: Color(0xFF7D6C63),
      rule: Color(0xFF3E2F28),
      brand: Color(0xFFE8C4A8),
      onBrand: Color(0xFF2B1A14),
      stamp: Color(0xFFFF7A66),
      onStamp: Color(0xFF2B1A14),
    ),
  ),
  pistachioKulfi(
    light: _Base(
      paper: Color(0xFFF8F7EF),
      paperRaised: Color(0xFFFEFDF8),
      paperSunken: Color(0xFFEEEDE1),
      ink: Color(0xFF1E2A20),
      inkMuted: Color(0xFF56614F),
      inkFaint: Color(0xFF949C8C),
      rule: Color(0xFFDCDDCB),
      brand: Color(0xFF2F4A34),
      onBrand: Color(0xFFF6FAF1),
      stamp: Color(0xFFA56032),
      onStamp: Color(0xFFFFFFFF),
    ),
    dark: _Base(
      paper: Color(0xFF111611),
      paperRaised: Color(0xFF191F19),
      paperSunken: Color(0xFF222A22),
      ink: Color(0xFFE8EEDF),
      inkMuted: Color(0xFFB0BBA6),
      inkFaint: Color(0xFF707B69),
      rule: Color(0xFF333D32),
      brand: Color(0xFFB8D4B0),
      onBrand: Color(0xFF1E2A20),
      stamp: Color(0xFFF0A070),
      onStamp: Color(0xFF1E2A20),
    ),
  ),
  saffronBiryani(
    light: _Base(
      paper: Color(0xFFFBF6EC),
      paperRaised: Color(0xFFFFFDF7),
      paperSunken: Color(0xFFF3E9D7),
      ink: Color(0xFF2E1F0E),
      inkMuted: Color(0xFF6C5838),
      inkFaint: Color(0xFFA69277),
      rule: Color(0xFFE6D6BB),
      brand: Color(0xFF5A3A12),
      onBrand: Color(0xFFFFF8EC),
      stamp: Color(0xFF986516),
      onStamp: Color(0xFFFFFFFF),
    ),
    dark: _Base(
      paper: Color(0xFF17120B),
      paperRaised: Color(0xFF211A10),
      paperSunken: Color(0xFF2C2316),
      ink: Color(0xFFF4EAD9),
      inkMuted: Color(0xFFC3B091),
      inkFaint: Color(0xFF82705A),
      rule: Color(0xFF413423),
      brand: Color(0xFFE9C98F),
      onBrand: Color(0xFF2E1F0E),
      stamp: Color(0xFFF0B24A),
      onStamp: Color(0xFF2E1F0E),
    ),
  ),
  roseFalooda(
    light: _Base(
      paper: Color(0xFFFBF5F3),
      paperRaised: Color(0xFFFFFCFB),
      paperSunken: Color(0xFFF3E7E6),
      ink: Color(0xFF2E1720),
      inkMuted: Color(0xFF6E5560),
      inkFaint: Color(0xFFA68F98),
      rule: Color(0xFFE7D3D5),
      brand: Color(0xFF5B2A3A),
      onBrand: Color(0xFFFFF6F8),
      stamp: Color(0xFFC83B64),
      onStamp: Color(0xFFFFFFFF),
    ),
    dark: _Base(
      paper: Color(0xFF171013),
      paperRaised: Color(0xFF21171B),
      paperSunken: Color(0xFF2C1F25),
      ink: Color(0xFFF5E6EB),
      inkMuted: Color(0xFFC4ABB4),
      inkFaint: Color(0xFF826B74),
      rule: Color(0xFF42303A),
      brand: Color(0xFFEBB8C8),
      onBrand: Color(0xFF2E1720),
      stamp: Color(0xFFFF8FB0),
      onStamp: Color(0xFF2E1720),
    ),
  ),
  indigoInk(
    light: _Base(
      paper: Color(0xFFF7F6F2),
      paperRaised: Color(0xFFFDFCFA),
      paperSunken: Color(0xFFECEBE5),
      ink: Color(0xFF1B2235),
      inkMuted: Color(0xFF555B6E),
      inkFaint: Color(0xFF8F94A3),
      rule: Color(0xFFD9D8D0),
      brand: Color(0xFF22304F),
      onBrand: Color(0xFFF5F7FC),
      stamp: Color(0xFFC2412D),
      onStamp: Color(0xFFFFFFFF),
    ),
    dark: _Base(
      paper: Color(0xFF0F1219),
      paperRaised: Color(0xFF171B24),
      paperSunken: Color(0xFF20252F),
      ink: Color(0xFFE6E9F2),
      inkMuted: Color(0xFFA9AFC0),
      inkFaint: Color(0xFF6B7183),
      rule: Color(0xFF303646),
      brand: Color(0xFFB4C3E6),
      onBrand: Color(0xFF1B2235),
      stamp: Color(0xFFFF7A66),
      onStamp: Color(0xFF1B2235),
    ),
  )
  ;

  const ThemePreset({required _Base light, required _Base dark})
    : _light = light,
      _dark = dark;

  final _Base _light;
  final _Base _dark;

  static const ThemePreset fallback = ThemePreset.chocolateCherry;

  AppTokens tokens(Brightness brightness) => brightness == Brightness.dark
      ? _dark.toTokens(_darkSemantic)
      : _light.toTokens(_lightSemantic);
}

/// Per-preset paper, ink, brand and stamp tones.
class _Base {
  const _Base({
    required this.paper,
    required this.paperRaised,
    required this.paperSunken,
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.rule,
    required this.brand,
    required this.onBrand,
    required this.stamp,
    required this.onStamp,
  });

  final Color paper;
  final Color paperRaised;
  final Color paperSunken;
  final Color ink;
  final Color inkMuted;
  final Color inkFaint;
  final Color rule;
  final Color brand;
  final Color onBrand;
  final Color stamp;
  final Color onStamp;

  AppTokens toTokens(_Semantic s) => AppTokens(
    paper: paper,
    paperRaised: paperRaised,
    paperSunken: paperSunken,
    ink: ink,
    inkMuted: inkMuted,
    inkFaint: inkFaint,
    rule: rule,
    brand: brand,
    onBrand: onBrand,
    stamp: stamp,
    onStamp: onStamp,
    success: s.success,
    successSoft: s.successSoft,
    warning: s.warning,
    highlight: s.highlight,
    onHighlight: s.onHighlight,
    danger: s.danger,
    dangerSoft: s.dangerSoft,
    info: s.info,
  );
}

/// Status colours shared by every preset.
class _Semantic {
  const _Semantic({
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.highlight,
    required this.onHighlight,
    required this.danger,
    required this.dangerSoft,
    required this.info,
  });

  final Color success;
  final Color successSoft;
  final Color warning;
  final Color highlight;
  final Color onHighlight;
  final Color danger;
  final Color dangerSoft;
  final Color info;
}

const _lightSemantic = _Semantic(
  success: Color(0xFF2F6B3A),
  successSoft: Color(0xFFE3F0E2),
  warning: Color(0xFF8A5A00),
  highlight: Color(0xFFFCEBB6),
  onHighlight: Color(0xFF5C4300),
  danger: Color(0xFF8E1B1B),
  dangerSoft: Color(0xFFF7E1DD),
  info: Color(0xFF2E5E7A),
);

const _darkSemantic = _Semantic(
  success: Color(0xFF8FCB97),
  successSoft: Color(0xFF1F3323),
  warning: Color(0xFFF3C969),
  highlight: Color(0xFF4A3B12),
  onHighlight: Color(0xFFFCEBB6),
  danger: Color(0xFFFF9C8F),
  dangerSoft: Color(0xFF3D1A16),
  info: Color(0xFF9CC6E0),
);
