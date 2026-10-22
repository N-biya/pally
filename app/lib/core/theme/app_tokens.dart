import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// 4-pt spacing scale (FE §2.5).
abstract final class AppSpace {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;
  static const double s56 = 56;

  /// Screen side padding.
  static const double screen = s16;

  /// Gap between order slips.
  static const double betweenSlips = s12;
}

/// Corner radii (FE §2.5).
abstract final class AppRadius {
  static const double slip = 14;
  static const double input = 12;
  static const double button = 12;
  static const double chip = 8;
  static const double sheet = 24;
  static const double fab = 18;
}

/// Every colour token from FE §2.1, plus elevation derived from `ink`.
///
/// Read with `context.tokens` (see [AppTokensX]). Widgets never use raw
/// colours; they read these.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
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
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.highlight,
    required this.onHighlight,
    required this.danger,
    required this.dangerSoft,
    required this.info,
    this.ruleWidth = 1,
  });

  final Color paper;
  final Color paperRaised;
  final Color paperSunken;
  final Color ink;
  final Color inkMuted;
  final Color inkFaint;
  final Color rule;

  /// Pastel main colour for fills behind `ink` (selected states, bars).
  final Color brandSoft;
  final Color brand;
  final Color onBrand;
  final Color stamp;
  final Color onStamp;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color highlight;
  final Color onHighlight;
  final Color danger;
  final Color dangerSoft;
  final Color info;

  /// Hairline border width for slips and dividers.
  final double ruleWidth;

  /// `level1` soft shadow: only for sheets, FAB, snackbars, sticky footers.
  List<BoxShadow> get level1 => [
    BoxShadow(
      color: ink.withValues(alpha: 0.08),
      offset: const Offset(0, 2),
      blurRadius: 8,
    ),
  ];

  /// All colour tokens by name, for contrast tests and the dev gallery.
  Map<String, Color> get colors => {
    'paper': paper,
    'paperRaised': paperRaised,
    'paperSunken': paperSunken,
    'brandSoft': brandSoft,
    'ink': ink,
    'inkMuted': inkMuted,
    'inkFaint': inkFaint,
    'rule': rule,
    'brand': brand,
    'onBrand': onBrand,
    'stamp': stamp,
    'onStamp': onStamp,
    'success': success,
    'successSoft': successSoft,
    'warning': warning,
    'highlight': highlight,
    'onHighlight': onHighlight,
    'danger': danger,
    'dangerSoft': dangerSoft,
    'info': info,
  };

  @override
  AppTokens copyWith({
    Color? paper,
    Color? paperRaised,
    Color? paperSunken,
    Color? ink,
    Color? inkMuted,
    Color? inkFaint,
    Color? rule,
    Color? brandSoft,
    Color? brand,
    Color? onBrand,
    Color? stamp,
    Color? onStamp,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? highlight,
    Color? onHighlight,
    Color? danger,
    Color? dangerSoft,
    Color? info,
    double? ruleWidth,
  }) => AppTokens(
    paper: paper ?? this.paper,
    paperRaised: paperRaised ?? this.paperRaised,
    paperSunken: paperSunken ?? this.paperSunken,
    ink: ink ?? this.ink,
    inkMuted: inkMuted ?? this.inkMuted,
    inkFaint: inkFaint ?? this.inkFaint,
    rule: rule ?? this.rule,
    brandSoft: brandSoft ?? this.brandSoft,
    brand: brand ?? this.brand,
    onBrand: onBrand ?? this.onBrand,
    stamp: stamp ?? this.stamp,
    onStamp: onStamp ?? this.onStamp,
    success: success ?? this.success,
    successSoft: successSoft ?? this.successSoft,
    warning: warning ?? this.warning,
    highlight: highlight ?? this.highlight,
    onHighlight: onHighlight ?? this.onHighlight,
    danger: danger ?? this.danger,
    dangerSoft: dangerSoft ?? this.dangerSoft,
    info: info ?? this.info,
    ruleWidth: ruleWidth ?? this.ruleWidth,
  );

  @override
  AppTokens lerp(AppTokens? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppTokens(
      paper: c(paper, other.paper),
      paperRaised: c(paperRaised, other.paperRaised),
      paperSunken: c(paperSunken, other.paperSunken),
      ink: c(ink, other.ink),
      inkMuted: c(inkMuted, other.inkMuted),
      inkFaint: c(inkFaint, other.inkFaint),
      rule: c(rule, other.rule),
      brandSoft: c(brandSoft, other.brandSoft),
      brand: c(brand, other.brand),
      onBrand: c(onBrand, other.onBrand),
      stamp: c(stamp, other.stamp),
      onStamp: c(onStamp, other.onStamp),
      success: c(success, other.success),
      successSoft: c(successSoft, other.successSoft),
      warning: c(warning, other.warning),
      highlight: c(highlight, other.highlight),
      onHighlight: c(onHighlight, other.onHighlight),
      danger: c(danger, other.danger),
      dangerSoft: c(dangerSoft, other.dangerSoft),
      info: c(info, other.info),
      ruleWidth: lerpDouble(ruleWidth, other.ruleWidth, t)!,
    );
  }
}

extension AppTokensX on BuildContext {
  /// The active [AppTokens]. Every [ThemeData] built by `buildAppTheme` has one.
  AppTokens get tokens => Theme.of(this).extension<AppTokens>()!;
}
