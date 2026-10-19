import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/ai_field.dart';
import 'package:parchi/core/widgets/capture_sheet.dart';
import 'package:parchi/core/widgets/day_strip.dart';
import 'package:parchi/core/widgets/painters.dart';
import 'package:parchi/core/widgets/parchi_input.dart';

import '../../helpers/pump_widget.dart';

void main() {
  group('AiField', () {
    Future<TextEditingController> pumpField(
      WidgetTester tester,
      AiConfidence confidence, {
      String? snippet,
    }) async {
      final controller = TextEditingController(text: 'Saturday');
      addTearDown(controller.dispose);
      await pumpThemed(
        tester,
        AiField(
          confidence: confidence,
          sourceSnippet: snippet,
          editSignal: controller,
          child: ParchiInput(label: 'Date', controller: controller),
        ),
      );
      return controller;
    }

    Color? background(WidgetTester tester) {
      final box = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      return (box.decoration as BoxDecoration?)?.color;
    }

    bool hasDashedBorder(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .any((p) => p.foregroundPainter is DashedRRectPainter);

    testWidgets('high: plain field, no label', (tester) async {
      await pumpField(tester, AiConfidence.high);
      expect(find.byType(AnimatedContainer), findsNothing);
      expect(find.text('Check'), findsNothing);
    });

    testWidgets('medium: highlight + "Check", no dashed border', (
      tester,
    ) async {
      await pumpField(tester, AiConfidence.medium);
      final t = tester.element(find.byType(AiField)).tokens;
      expect(find.text('Check'), findsOneWidget);
      expect(background(tester), t.highlight);
      expect(hasDashedBorder(tester), isFalse);
    });

    for (final (c, label) in [
      (AiConfidence.low, 'Not sure'),
      (AiConfidence.missing, 'Missing'),
    ]) {
      testWidgets('${c.name}: highlight + dashed border + "$label"', (
        tester,
      ) async {
        await pumpField(tester, c);
        expect(find.text(label), findsOneWidget);
        expect(hasDashedBorder(tester), isTrue);
      });
    }

    testWidgets('editing clears the highlight', (tester) async {
      await pumpField(tester, AiConfidence.low);
      await tester.enterText(find.byType(TextField), 'Sunday');
      await tester.pumpAndSettle();
      expect(find.text('Not sure'), findsNothing);
      expect(hasDashedBorder(tester), isFalse);
    });

    testWidgets('info button shows the source snippet', (tester) async {
      await pumpField(
        tester,
        AiConfidence.medium,
        snippet: 'Saturday ko chahiye',
      );
      await tester.tap(find.byTooltip('Show where this came from'));
      await tester.pumpAndSettle();
      expect(find.text('From the message'), findsOneWidget);
      expect(find.text('“Saturday ko chahiye”'), findsOneWidget);
    });
  });

  group('DayStrip', () {
    // Sat 17 Oct 2026, noon Karachi.
    final now = DateTime.utc(2026, 10, 17, 7);
    final sat = DateTime.utc(2026, 10, 17);
    final sun = DateTime.utc(2026, 10, 18);
    final mon = DateTime.utc(2026, 10, 19);

    testWidgets('Today/Tomorrow labels, weekdays after', (tester) async {
      await pumpThemed(
        tester,
        DayStrip(selected: sat, onSelected: (_) {}, today: now),
      );
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Tomorrow'), findsOneWidget);
      expect(find.text('Mon'), findsWidgets);
      expect(find.text('17'), findsOneWidget);
    });

    testWidgets('selected day is a brand pill', (tester) async {
      await pumpThemed(
        tester,
        DayStrip(selected: sun, onSelected: (_) {}, today: now),
      );
      final t = tester.element(find.byType(DayStrip)).tokens;
      final pill = tester.widget<Material>(
        find
            .ancestor(of: find.text('18'), matching: find.byType(Material))
            .first,
      );
      expect(pill.color, t.brand);
    });

    testWidgets('order dots and spoken count', (tester) async {
      await pumpThemed(
        tester,
        DayStrip(
          selected: sat,
          onSelected: (_) {},
          today: now,
          orderCounts: {sat: 7, mon: 1},
        ),
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Today, .*, 7 orders$')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp(r'1 order$')), findsOneWidget);
    });

    testWidgets('tap selects a day', (tester) async {
      DateTime? picked;
      await pumpThemed(
        tester,
        DayStrip(selected: sat, onSelected: (d) => picked = d, today: now),
      );
      await tester.tap(find.text('Mon').first);
      expect(picked, mon);
    });

    testWidgets('long-press opens the month sheet', (tester) async {
      await pumpThemed(
        tester,
        DayStrip(selected: sat, onSelected: (_) {}, today: now),
      );
      await tester.longPress(find.text('Today'));
      await tester.pumpAndSettle();
      expect(find.text('Pick a date'), findsOneWidget);
      expect(find.byType(CalendarDatePicker), findsOneWidget);
    });

    testWidgets('Urdu labels', (tester) async {
      await pumpThemed(
        tester,
        DayStrip(selected: sat, onSelected: (_) {}, today: now),
        locale: const Locale('ur'),
      );
      expect(find.text('آج'), findsOneWidget);
      expect(find.text('کل'), findsOneWidget);
    });
  });

  group('CaptureSheet', () {
    testWidgets('three options and the share tip; tap closes and acts', (
      tester,
    ) async {
      final calls = <String>[];
      await pumpThemed(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => CaptureSheet.show(
              context,
              onPaste: () => calls.add('paste'),
              onVoice: () => calls.add('voice'),
              onManual: () => calls.add('manual'),
            ),
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Paste message'), findsOneWidget);
      expect(find.text('Record voice order'), findsOneWidget);
      expect(find.text('Write it myself'), findsOneWidget);
      expect(find.textContaining('long-press the message'), findsOneWidget);

      await tester.tap(find.text('Record voice order'));
      await tester.pumpAndSettle();
      expect(calls, ['voice']);
      expect(find.text('Paste message'), findsNothing);
    });
  });
}
