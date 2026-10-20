import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/l10n/generated/app_localizations.dart';
import 'package:parchi/core/utils/offscreen_render.dart';
import 'package:parchi/core/utils/share.dart';
import 'package:parchi/features/prep/application/prep_share.dart';
import 'package:parchi/features/prep/domain/prep_aggregation.dart';
import 'package:parchi/features/prep/presentation/prep_share_bar.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';

PrepLine line(
  String name,
  double qty, {
  String? variant,
  bool fromNew = false,
  List<PrepNote> notes = const [],
}) => PrepLine(key: name, name: name, variantName: variant)
  ..quantity = qty
  ..fromNew = fromNew
  ..notes.addAll(notes);

final day = DateTime.utc(2026, 10, 20);
final List<PrepGroup> groups = [
  (
    start: 600,
    end: 720,
    anyTime: false,
    lines: [
      line(
        'Chocolate cake',
        7,
        variant: '2 lb',
        notes: [(orderNumber: 1024, note: 'Happy Birthday Ali')],
      ),
    ],
  ),
  (
    start: null,
    end: null,
    anyTime: true,
    lines: [line('Cupcakes', 60, fromNew: true), line('Biryani', 1.5)],
  ),
];

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  test('text: title, quantities, variants, notes, NEW', () {
    expect(
      prepListText(day, groups, en, byWindow: false),
      'Prep list · Tue 20 Oct\n'
      '7 × Chocolate cake — 2 lb\n'
      '    #1024 “Happy Birthday Ali”\n'
      '60 × Cupcakes (NEW)\n'
      '1.5 × Biryani',
    );
  });

  test('text: grouped by time', () {
    final text = prepListText(day, groups, en, byWindow: true);
    expect(text, contains('\n\nAny time\n60 × Cupcakes'));
    expect(text.split('\n')[2], isNot('Any time'));
  });

  late List<({String? text, List<String> files})> shared;
  late Directory dir;

  Future<void> pump(WidgetTester tester) async {
    shared = [];
    dir = Directory.systemTemp.createTempSync('prep');
    addTearDown(() => dir.deleteSync(recursive: true));
    await pumpRouted(
      tester,
      Scaffold(
        bottomNavigationBar: PrepShareBar(
          day: day,
          groups: groups,
          byWindow: true,
          renderImage: (ticket, {required width}) async => [1, 2, 3],
          tempDir: () async => dir,
        ),
      ),
      overrides: [
        ...await appOverrides(),
        sharerProvider.overrideWithValue(({text, files = const []}) async {
          shared.add((text: text, files: files));
        }),
      ],
    );
  }

  testWidgets('share as text', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Share as text'));
    await tester.pump();
    expect(shared.single.text, startsWith('Prep list · Tue 20 Oct'));
  });

  testWidgets('share as picture writes a PNG and shares the file', (
    tester,
  ) async {
    await pump(tester);
    await tester.runAsync(() async {
      await tester.tap(find.text('Share as picture'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    final path = shared.single.files.single;
    expect(path, endsWith('prep-2026-10-20.png'));
    expect(File(path).readAsBytesSync(), [1, 2, 3]);
  });

  testWidgets('the off-screen renderer produces a PNG', (tester) async {
    final png = await tester.runAsync(
      () => renderToPng(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: ColoredBox(
            color: Color(0xFFFFFFFF),
            child: SizedBox(height: 40),
          ),
        ),
        width: 100,
        pixelRatio: 1,
      ),
    );
    // PNG signature.
    expect(png!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
  });
}
