import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/theme/effects_controller.dart';
import 'package:parchi/core/theme/illustration_colors.dart';
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/paper_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_widget.dart';

void main() {
  test('every illustration has an SVG using only the placeholder colours', () {
    for (final i in Illustration.values) {
      final file = File(i.asset);
      expect(file.existsSync(), isTrue, reason: i.asset);
      final colours = RegExp('#[0-9A-Fa-f]{6}')
          .allMatches(file.readAsStringSync())
          .map((m) => m[0]!.toUpperCase())
          .toSet();
      expect(colours.difference({'#0000FF', '#FF0000'}), isEmpty);
    }
  });

  test('TokenColorMapper swaps placeholders and keeps others', () {
    const brand = Color(0xFF4A2C21);
    const accent = Color(0xFFC2412D);
    const mapper = TokenColorMapper(brand: brand, accent: accent);
    Color map(Color c) => mapper.substitute(null, 'path', 'stroke', c);
    expect(map(TokenColorMapper.sourceBrand), brand);
    expect(map(TokenColorMapper.sourceAccent), accent);
    expect(map(const Color(0xFF123456)), const Color(0xFF123456));
  });

  testWidgets('AppIllustration renders the asset and is decorative', (
    tester,
  ) async {
    await pumpThemed(tester, const AppIllustration(Illustration.emptyOrders));
    final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(svg.excludeFromSemantics, isTrue);
  });

  group('PaperBackground texture', () {
    Future<bool> textured(
      WidgetTester tester, {
      Brightness brightness = Brightness.light,
      bool reduceEffects = false,
      bool reduceMotion = false,
    }) async {
      SharedPreferences.setMockInitialValues({
        ReduceEffectsController.key: reduceEffects,
      });
      final prefs = await SharedPreferences.getInstance();
      await pumpThemed(
        tester,
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const PaperBackground(child: SizedBox(width: 50, height: 50)),
        ),
        brightness: brightness,
        reduceMotion: reduceMotion,
      );
      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(PaperBackground),
          matching: find.byType(DecoratedBox),
        ),
      );
      return (box.decoration as BoxDecoration).image != null;
    }

    testWidgets('on in light mode', (tester) async {
      expect(await textured(tester), isTrue);
    });
    testWidgets('off in dark mode', (tester) async {
      expect(await textured(tester, brightness: Brightness.dark), isFalse);
    });
    testWidgets('off with reduce effects', (tester) async {
      expect(await textured(tester, reduceEffects: true), isFalse);
    });
    testWidgets('off when the system disables animations', (tester) async {
      expect(await textured(tester, reduceMotion: true), isFalse);
    });
  });
}
