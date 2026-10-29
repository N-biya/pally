@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/features/catalog/application/menu_card.dart';
import 'package:parchi/features/catalog/presentation/widgets/menu_card.dart';

import '../features/catalog/menu_card_test.dart' show sampleMenu;
import '../helpers/fonts.dart';
import '../helpers/pump_widget.dart';

/// GROW-01: the menu card in English and Urdu. Update with
/// `./tool/dev.ps1 goldens`.
void main() {
  setUpAll(loadAppFonts);

  for (final (lang, name) in [
    ('en', 'Sweet Tooth Bakes'),
    ('ur', 'سویٹ ٹوتھ بیکس'),
  ]) {
    testWidgets('menu card $lang', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpThemed(
        tester,
        SizedBox(
          width: 360,
          child: RepaintBoundary(
            key: const ValueKey('card'),
            child: MenuCard(
              businessName: name,
              lines: menuCardLines(sampleMenu(), languageCode: lang),
              pageUrl: 'https://pally.pages.dev/sweet-tooth',
              headline: lang == 'ur' ? 'عید اسپیشل' : 'Eid special',
              stickers: const [(emoji: '🌙', x: .95, y: .3)],
            ),
          ),
        ),
        locale: Locale(lang),
      );
      await expectLater(
        find.byKey(const ValueKey('card')),
        matchesGoldenFile('goldens/menu_card_$lang.png'),
      );
    });
  }
}
