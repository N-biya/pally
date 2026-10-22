import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show Brightness;
import 'package:parchi/core/theme/app_tokens.dart';

/// Built-in theme presets (FE §2.2).
///
/// Light mode: paper is tinted with the pastel main colour ([_Base.brandSoft]),
/// `brand` is a deeper shade of it for text and icons, and `stamp` is a deep
/// highlight. Dark mode keeps dark paper with the same hues. Every value was
/// generated and AA-checked against `contrastPairs` (incl. the shared
/// semantic colours). Semantic colours (success, warning, highlight, danger,
/// info) are shared.
enum ThemePreset {
  peachCream(
    light: _Base(
      paper: Color(0xFFFDEEE3),
      paperRaised: Color(0xFFFEF8F3),
      paperSunken: Color(0xFFF8E2D3),
      ink: Color(0xFF281D15),
      inkMuted: Color(0xFF726155),
      inkFaint: Color(0xFF8C7D73),
      rule: Color(0xFFE9CDBA),
      brandSoft: Color(0xFFF8CBAA),
      brand: Color(0xFF9A5A2D),
      onBrand: Color(0xFFFEF8F3),
      stamp: Color(0xFFBD430F),
      onStamp: Color(0xFFFFFFFF),
    ),
    dark: _Base(
      paper: Color(0xFF17120F),
      paperRaised: Color(0xFF201A15),
      paperSunken: Color(0xFF2C241E),
      ink: Color(0xFFF3ECE7),
      inkMuted: Color(0xFFBEB4AC),
      inkFaint: Color(0xFF7C716A),
      rule: Color(0xFF413730),
      brandSoft: Color(0xFF5B412F),
      brand: Color(0xFFF7BF97),
      onBrand: Color(0xFF281D15),
      stamp: Color(0xFFF28B5F),
      onStamp: Color(0xFF281D15),
    ),
  ),
  blushPink(
    light: _Base(
      paper: Color(0xFFFBE4EA),
      paperRaised: Color(0xFFFDF4F6),
      paperSunken: Color(0xFFF6D5DD),
      ink: Color(0xFF28151A),
      inkMuted: Color(0xFF75575E),
      inkFaint: Color(0xFF8C7379),
      rule: Color(0xFFE6BCC7),
      brandSoft: Color(0xFFF4AFC0),
      brand: Color(0xFF9E2E4A),
      onBrand: Color(0xFFFDF4F6),
      stamp: Color(0xFFC41C54),
      onStamp: Color(0xFFFFFFFF),
    ),
    dark: _Base(
      paper: Color(0xFF170F11),
      paperRaised: Color(0xFF201518),
      paperSunken: Color(0xFF2C1E21),
      ink: Color(0xFFF3E7EA),
      inkMuted: Color(0xFFB7A4A9),
      inkFaint: Color(0xFF7C6A6E),
      rule: Color(0xFF413034),
      brandSoft: Color(0xFF5B2F3A),
      brand: Color(0xFFF19DB2),
      onBrand: Color(0xFF28151A),
      stamp: Color(0xFFE96793),
      onStamp: Color(0xFF28151A),
    ),
  ),
  mintGreen(
    light: _Base(
      paper: Color(0xFFE9F7F0),
      paperRaised: Color(0xFFF6FBF9),
      paperSunken: Color(0xFFDCEFE6),
      ink: Color(0xFF15281F),
      inkMuted: Color(0xFF526F61),
      inkFaint: Color(0xFF70897D),
      rule: Color(0xFFC5DDD1),
      brandSoft: Color(0xFFBCE6D1),
      brand: Color(0xFF2E7A54),
      onBrand: Color(0xFFF6FBF9),
      stamp: Color(0xFF127D56),
      onStamp: Color(0xFFFFFFFF),
    ),
    dark: _Base(
      paper: Color(0xFF0F1713),
      paperRaised: Color(0xFF15201B),
      paperSunken: Color(0xFF1E2C25),
      ink: Color(0xFFE7F3ED),
      inkMuted: Color(0xFFBDCBC4),
      inkFaint: Color(0xFF6A7C73),
      rule: Color(0xFF304138),
      brandSoft: Color(0xFF2F5B45),
      brand: Color(0xFFAEE0C7),
      onBrand: Color(0xFF15281F),
      stamp: Color(0xFF67E9BA),
      onStamp: Color(0xFF15281F),
    ),
  ),
  lavenderMist(
    light: _Base(
      paper: Color(0xFFEDE7F8),
      paperRaised: Color(0xFFF7F5FC),
      paperSunken: Color(0xFFE2DAF1),
      ink: Color(0xFF1C1528),
      inkMuted: Color(0xFF665B7B),
      inkFaint: Color(0xFF7E768F),
      rule: Color(0xFFCCC2E0),
      brandSoft: Color(0xFFC9B8EA),
      brand: Color(0xFF532E9E),
      onBrand: Color(0xFFF7F5FC),
      stamp: Color(0xFF6E2EB8),
      onStamp: Color(0xFFFFFFFF),
    ),
    dark: _Base(
      paper: Color(0xFF120F17),
      paperRaised: Color(0xFF191520),
      paperSunken: Color(0xFF231E2C),
      ink: Color(0xFFEBE7F3),
      inkMuted: Color(0xFFAAA4B7),
      inkFaint: Color(0xFF706A7C),
      rule: Color(0xFF353041),
      brandSoft: Color(0xFF3E2F5B),
      brand: Color(0xFFBDA8E6),
      onBrand: Color(0xFF1C1528),
      stamp: Color(0xFFA574DC),
      onStamp: Color(0xFF1C1528),
    ),
  ),
  skyBlue(
    light: _Base(
      paper: Color(0xFFE6F1FA),
      paperRaised: Color(0xFFF4F9FD),
      paperSunken: Color(0xFFD7E7F4),
      ink: Color(0xFF152028),
      inkMuted: Color(0xFF556572),
      inkFaint: Color(0xFF73818C),
      rule: Color(0xFFBFD3E3),
      brandSoft: Color(0xFFB3D4EF),
      brand: Color(0xFF2E6C9E),
      onBrand: Color(0xFFF4F9FD),
      stamp: Color(0xFF2E57B8),
      onStamp: Color(0xFFFFFFFF),
    ),
    dark: _Base(
      paper: Color(0xFF0F1417),
      paperRaised: Color(0xFF151B20),
      paperSunken: Color(0xFF1E262C),
      ink: Color(0xFFE7EEF3),
      inkMuted: Color(0xFFACB6BE),
      inkFaint: Color(0xFF6A747C),
      rule: Color(0xFF303941),
      brandSoft: Color(0xFF2F475B),
      brand: Color(0xFFA2CBEB),
      onBrand: Color(0xFF152028),
      stamp: Color(0xFF7493DC),
      onStamp: Color(0xFF152028),
    ),
  ),
  butterYellow(
    light: _Base(
      paper: Color(0xFFFDF7E2),
      paperRaised: Color(0xFFFEFCF3),
      paperSunken: Color(0xFFF9F0D2),
      ink: Color(0xFF282315),
      inkMuted: Color(0xFF726B55),
      inkFaint: Color(0xFF8C8673),
      rule: Color(0xFFEADEB8),
      brandSoft: Color(0xFFFAE7A8),
      brand: Color(0xFF826D26),
      onBrand: Color(0xFFFEFCF3),
      stamp: Color(0xFFA95C04),
      onStamp: Color(0xFFFFFFFF),
    ),
    dark: _Base(
      paper: Color(0xFF17150F),
      paperRaised: Color(0xFF201E15),
      paperSunken: Color(0xFF2C291E),
      ink: Color(0xFFF3F0E7),
      inkMuted: Color(0xFFC9C6BA),
      inkFaint: Color(0xFF7C786A),
      rule: Color(0xFF413D30),
      brandSoft: Color(0xFF5B512F),
      brand: Color(0xFFF9E294),
      onBrand: Color(0xFF282315),
      stamp: Color(0xFFFBAE56),
      onStamp: Color(0xFF282315),
    ),
  ),
  lilacDream(
    light: _Base(
      paper: Color(0xFFF6EAF5),
      paperRaised: Color(0xFFFBF6FB),
      paperSunken: Color(0xFFEEDDED),
      ink: Color(0xFF281526),
      inkMuted: Color(0xFF785976),
      inkFaint: Color(0xFF8F768C),
      rule: Color(0xFFDCC6DA),
      brandSoft: Color(0xFFE3BFE0),
      brand: Color(0xFF8F3D88),
      onBrand: Color(0xFFFBF6FB),
      stamp: Color(0xFFB2348C),
      onStamp: Color(0xFFFFFFFF),
    ),
    dark: _Base(
      paper: Color(0xFF170F16),
      paperRaised: Color(0xFF20151F),
      paperSunken: Color(0xFF2C1E2B),
      ink: Color(0xFFF3E7F2),
      inkMuted: Color(0xFFB9A6B8),
      inkFaint: Color(0xFF7C6A7A),
      rule: Color(0xFF41303F),
      brandSoft: Color(0xFF5B2F57),
      brand: Color(0xFFDDB0DA),
      onBrand: Color(0xFF281526),
      stamp: Color(0xFFD879BB),
      onStamp: Color(0xFF281526),
    ),
  ),
  coralSunset(
    light: _Base(
      paper: Color(0xFFFDE7E3),
      paperRaised: Color(0xFFFEF5F3),
      paperSunken: Color(0xFFF8D9D3),
      ink: Color(0xFF281815),
      inkMuted: Color(0xFF755C57),
      inkFaint: Color(0xFF8C7773),
      rule: Color(0xFFE9C1BA),
      brandSoft: Color(0xFFF8B7AA),
      brand: Color(0xFF9E412E),
      onBrand: Color(0xFFFEF5F3),
      stamp: Color(0xFFC9221D),
      onStamp: Color(0xFFFFFFFF),
    ),
    dark: _Base(
      paper: Color(0xFF17110F),
      paperRaised: Color(0xFF201715),
      paperSunken: Color(0xFF2C201E),
      ink: Color(0xFFF3E9E7),
      inkMuted: Color(0xFFB9AAA6),
      inkFaint: Color(0xFF7C6D6A),
      rule: Color(0xFF413230),
      brandSoft: Color(0xFF5B362F),
      brand: Color(0xFFF7A797),
      onBrand: Color(0xFF281815),
      stamp: Color(0xFFE96C67),
      onStamp: Color(0xFF281815),
    ),
  ),
  ;

  const ThemePreset({required _Base light, required _Base dark})
    : _light = light,
      _dark = dark;

  final _Base _light;
  final _Base _dark;

  static const ThemePreset fallback = ThemePreset.peachCream;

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
    required this.brandSoft,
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

  /// The pastel main colour (light) / its dark container tone (dark).
  final Color brandSoft;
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
    brandSoft: brandSoft,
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
