import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/theme/app_theme.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/theme/presets.dart';

void main() {
  final tokens = ThemePreset.chocolateCherry.tokens(Brightness.light);
  final en = AppTypography.forLanguage('en', tokens);
  final ur = AppTypography.forLanguage('ur', tokens);

  double lineHeight(TextStyle s) => s.fontSize! * s.height!;

  test('English scale matches FE §2.4', () {
    final expected = <String, (TextStyle, String, double, double, FontWeight)>{
      'displayL': (en.displayL, AppFonts.display, 34, 40, FontWeight.w600),
      'titleL': (en.titleL, AppFonts.display, 26, 32, FontWeight.w600),
      'titleM': (en.titleM, AppFonts.display, 20, 26, FontWeight.w600),
      'bodyL': (en.bodyL, AppFonts.body, 16, 24, FontWeight.w400),
      'bodyM': (en.bodyM, AppFonts.body, 14, 20, FontWeight.w400),
      'label': (en.label, AppFonts.body, 14, 18, FontWeight.w600),
      'caption': (en.caption, AppFonts.body, 12, 16, FontWeight.w500),
      'numL': (en.numL, AppFonts.mono, 24, 28, FontWeight.w600),
      'numM': (en.numM, AppFonts.mono, 16, 22, FontWeight.w500),
      'numS': (en.numS, AppFonts.mono, 13, 18, FontWeight.w500),
      'stamp': (en.stamp, AppFonts.body, 11, 14, FontWeight.w700),
    };
    for (final MapEntry(key: name, value: e) in expected.entries) {
      final (style, family, size, lh, weight) = e;
      expect(style.fontFamily, family, reason: name);
      expect(style.fontSize, size, reason: name);
      expect(lineHeight(style), closeTo(lh, 0.001), reason: name);
      expect(style.fontWeight, weight, reason: name);
    }
    expect(en.stamp.letterSpacing, 0.8);
    expect(en.uppercaseStamps, isTrue);
  });

  test('mono styles use tabular figures', () {
    for (final s in [en.numL, en.numM, en.numS, ur.numL, ur.numM, ur.numS]) {
      expect(s.fontFeatures, contains(const FontFeature.tabularFigures()));
    }
  });

  test('Urdu: Nastaliq, body +1 sp, line height ×1.6, no uppercase', () {
    for (final s in [ur.displayL, ur.titleL, ur.bodyL, ur.label, ur.stamp]) {
      expect(s.fontFamily, AppFonts.urdu);
      expect(s.letterSpacing, 0);
    }
    expect(ur.titleL.fontWeight, FontWeight.w600);
    expect(ur.bodyL.fontSize, 17);
    expect(ur.caption.fontSize, 13);
    expect(ur.titleL.fontSize, 26, reason: 'headlines keep their size');
    expect(lineHeight(ur.bodyL), closeTo(24 * 1.6, 0.001));
    expect(lineHeight(ur.titleL), closeTo(32 * 1.6, 0.001));
    expect(ur.uppercaseStamps, isFalse);
  });

  test('Urdu numbers stay in Plex Mono, unchanged', () {
    expect(ur.numM.fontFamily, AppFonts.mono);
    expect(ur.numM.fontSize, en.numM.fontSize);
    expect(ur.numM.height, en.numM.height);
  });

  testWidgets('theme follows the locale automatically', (tester) async {
    late AppTypography seen;
    Widget app(Locale locale) => MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ur')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: buildAppTheme(tokens, Brightness.light),
      builder: (context, child) => Theme(
        data: localizeTheme(
          Theme.of(context),
          Localizations.localeOf(context).languageCode,
        ),
        child: child!,
      ),
      home: Builder(
        builder: (context) {
          seen = context.type;
          return const SizedBox();
        },
      ),
    );

    await tester.pumpWidget(app(const Locale('en')));
    expect(seen.bodyL.fontFamily, AppFonts.body);

    await tester.pumpWidget(app(const Locale('ur')));
    expect(seen.bodyL.fontFamily, AppFonts.urdu);
    expect(seen.uppercaseStamps, isFalse);
  });
}
