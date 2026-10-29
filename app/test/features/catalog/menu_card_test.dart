import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/utils/share.dart';
import 'package:parchi/features/catalog/application/catalog_list.dart';
import 'package:parchi/features/catalog/application/menu_card.dart';
import 'package:parchi/features/catalog/presentation/menu_card_screen.dart';
import 'package:parchi/features/catalog/presentation/widgets/menu_card.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';
import 'catalog_screen_test.dart' show product, variant;

List<CatalogEntry> sampleMenu() => catalogEntries(
  [
    product('a', 'Chocolate cake', ur: 'چاکلیٹ کیک').copyWith(isPublic: true),
    product('b', 'Cupcakes', price: 15000).copyWith(isPublic: true),
    product('c', 'Secret recipe'),
    product('d', 'Old pie', active: false).copyWith(isPublic: true),
  ],
  {
    'a': [variant('a', 250000), variant('a', 480000)],
  },
);

final Uint8List png = img.encodePng(img.Image(width: 2, height: 2));

void main() {
  test('menu card lists active public products with prices', () {
    final lines = menuCardLines(sampleMenu(), languageCode: 'en');
    expect(lines, [
      (name: 'Chocolate cake', price: 'Rs 2,500–4,800'),
      (name: 'Cupcakes', price: 'Rs 150'),
    ]);
  });

  test('Urdu card uses the Urdu name when there is one', () {
    final names = menuCardLines(
      sampleMenu(),
      languageCode: 'ur',
    ).map((l) => l.name);
    expect(names, ['چاکلیٹ کیک', 'Cupcakes']);
  });

  late List<String> shared;
  late Directory dir;

  Future<void> pump(WidgetTester tester, {bool page = true}) async {
    shared = [];
    final made = dir = Directory.systemTemp.createTempSync('menu');
    addTearDown(() => made.deleteSync(recursive: true));
    await pumpRouted(
      tester,
      MenuCardScreen(
        renderImage:
            (card, {required width, maxHeight = 0, pixelRatio = 1}) async =>
                png,
        tempDir: () async => dir,
      ),
      overrides: [
        ...await appOverrides(),
        currentBusinessProvider.overrideWithValue(
          AsyncData(
            fullBusiness().copyWith(
              publicSlug: 'sweet-tooth',
              pageEnabled: page,
            ),
          ),
        ),
        catalogEntriesProvider.overrideWithValue(AsyncData(sampleMenu())),
        sharerProvider.overrideWithValue(({text, files = const []}) async {
          shared.addAll(files);
        }),
      ],
    );
  }

  testWidgets('shows the QR only when the order page is on', (tester) async {
    await pump(tester);
    expect(find.text('Scan to order'), findsOneWidget);
    expect(find.text('Chocolate cake'), findsOneWidget);
    expect(find.text('Secret recipe'), findsNothing);

    await pump(tester, page: false);
    expect(find.text('Scan to order'), findsNothing);
  });

  testWidgets('EN/UR toggle switches the card language', (tester) async {
    await pump(tester);
    await tester.tap(find.text('اردو'));
    await tester.pumpAndSettle();
    final card = find.byType(MenuCard);
    expect(
      find.descendant(of: card, matching: find.text('چاکلیٹ کیک')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('مینو')),
      findsOneWidget,
    );
  });

  for (final (label, ext) in [('Picture', 'png'), ('PDF', 'pdf')]) {
    testWidgets('share as $label', (tester) async {
      await pump(tester);
      await tester.runAsync(() async {
        await tester.tap(find.text(label));
        for (var i = 0; i < 50 && shared.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      });
      await tester.pump();
      expect(shared.single, endsWith('menu-en.$ext'));
      final bytes = File(shared.single).readAsBytesSync();
      expect(
        ext == 'png' ? bytes : bytes.take(4),
        ext == 'png' ? png : '%PDF'.codeUnits,
      );
    });
  }
}
