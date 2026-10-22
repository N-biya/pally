import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/contrast.dart';
import 'package:parchi/core/theme/custom_theme.dart';

void main() {
  group('contrastRatio', () {
    test('black on white is 21, same colour is 1', () {
      const black = Color(0xFF000000);
      const white = Color(0xFFFFFFFF);
      expect(contrastRatio(black, white), closeTo(21, 0.01));
      expect(contrastRatio(white, black), closeTo(21, 0.01));
      expect(contrastRatio(white, white), 1);
    });

    test('known pair: #767676 on white is ~4.54', () {
      expect(
        contrastRatio(const Color(0xFF767676), const Color(0xFFFFFFFF)),
        closeTo(4.54, 0.01),
      );
    });

    test('meetsAA honours the large-text threshold', () {
      const grey = Color(0xFF949494); // ~3.03 on white
      const white = Color(0xFFFFFFFF);
      expect(meetsAA(grey, white), isFalse);
      expect(meetsAA(grey, white, largeText: true), isTrue);
    });
  });

  void expectAccessible(AppTokens t, String label) {
    final c = t.colors;
    for (final (fg, bg, min) in contrastPairs) {
      final ratio = contrastRatio(c[fg]!, c[bg]!);
      expect(
        ratio,
        greaterThanOrEqualTo(min),
        reason: '$label: $fg on $bg = ${ratio.toStringAsFixed(2)}',
      );
    }
  }

  void expectThemeAccessible(Color brand, Color stamp) {
    final theme = generateCustomTheme(brand: brand, stamp: stamp);
    final label = 'brand ${_hex(brand)} stamp ${_hex(stamp)}';
    expectAccessible(theme.light, '$label light');
    expectAccessible(theme.dark, '$label dark');
  }

  test('20 random colour pairs all produce AA themes', () {
    final rng = Random(20261017);
    Color random() => Color(0xFF000000 | rng.nextInt(0xFFFFFF + 1));
    for (var i = 0; i < 20; i++) {
      expectThemeAccessible(random(), random());
    }
  });

  group('edge cases', () {
    const cases = {
      'pure yellow': Color(0xFFFFFF00),
      'near-white': Color(0xFFFAFAFA),
      'near-black': Color(0xFF050505),
      'pure white': Color(0xFFFFFFFF),
      'pure black': Color(0xFF000000),
      'pure blue': Color(0xFF0000FF),
      'neon green': Color(0xFF39FF14),
    };
    for (final MapEntry(key: name, value: colour) in cases.entries) {
      test('$name as brand and stamp', () {
        expectThemeAccessible(colour, colour);
        expectThemeAccessible(colour, const Color(0xFFC2412D));
        expectThemeAccessible(const Color(0xFF4A2C21), colour);
      });
    }
  });

  group('adjusted flag', () {
    test('false when a pastel main and a deep highlight already pass', () {
      const main = Color(0xFFF8CBAA);
      const stamp = Color(0xFF8E2A12);
      final theme = generateCustomTheme(brand: main, stamp: stamp);
      expect(theme.adjusted, isFalse);
      expect(theme.light.brandSoft, main);
      expect(theme.light.stamp, stamp);
    });

    test('true when a colour had to move, and hue is kept', () {
      const yellow = Color(0xFFFFFF00);
      final theme = generateCustomTheme(
        brand: const Color(0xFF4A2C21),
        stamp: yellow,
      );
      expect(theme.adjusted, isTrue);
      expect(theme.light.stamp, isNot(yellow));
      final hue = HSVColor.fromColor(theme.light.stamp).hue;
      expect(hue, closeTo(HSVColor.fromColor(yellow).hue, 15));
    });
  });

  test('backgrounds are never pure black or white', () {
    final theme = generateCustomTheme(
      brand: const Color(0xFF000000),
      stamp: const Color(0xFFFFFFFF),
    );
    for (final b in Brightness.values) {
      final t = theme.tokens(b);
      for (final bg in [t.paper, t.paperRaised, t.paperSunken]) {
        expect(bg, isNot(const Color(0xFF000000)));
        expect(bg, isNot(const Color(0xFFFFFFFF)));
      }
    }
  });
}

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
