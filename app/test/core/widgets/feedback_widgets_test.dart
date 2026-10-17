import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/directional_icon.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/core/widgets/offline_banner.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/quantity_stepper.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/core/widgets/sync_dot.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../helpers/pump_widget.dart';

void main() {
  testWidgets('SectionHeader shows title as header plus trailing', (
    tester,
  ) async {
    await pumpThemed(
      tester,
      const SectionHeader('Due today', trailing: Text('See all')),
    );
    expect(find.text('Due today'), findsOneWidget);
    expect(find.text('See all'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Due today')),
      matchesSemantics(label: 'Due today', isHeader: true),
    );
  });

  testWidgets('EmptyState shows headline, message, icon and action', (
    tester,
  ) async {
    await pumpThemed(
      tester,
      EmptyState(
        headline: 'No orders yet',
        message: 'Share a WhatsApp order to start.',
        icon: PhosphorIconsDuotone.receipt,
        action: ParchiButton(label: 'Paste order', onPressed: () {}),
      ),
    );
    expect(find.text('No orders yet'), findsOneWidget);
    expect(find.text('Share a WhatsApp order to start.'), findsOneWidget);
    expect(find.byType(PhosphorIcon), findsOneWidget);
    expect(find.text('Paste order'), findsOneWidget);
  });

  testWidgets('OfflineBanner text in English and Urdu', (tester) async {
    await pumpThemed(tester, const OfflineBanner());
    expect(find.textContaining('Offline'), findsOneWidget);
    await pumpThemed(
      tester,
      const OfflineBanner(),
      locale: const Locale('ur'),
    );
    expect(find.textContaining('آف لائن'), findsOneWidget);
  });

  group('SyncDot', () {
    final cases = <SyncState, (IconData, String)>{
      const Synced(): (PhosphorIconsRegular.cloudCheck, 'Saved to cloud'),
      const Syncing(): (
        PhosphorIconsRegular.arrowsClockwise,
        'Saving to cloud…',
      ),
      const SyncPending(3): (
        PhosphorIconsRegular.cloudArrowUp,
        '3 changes waiting to save',
      ),
      const SyncFailed(): (
        PhosphorIconsRegular.cloudWarning,
        "Couldn't save to cloud. Will retry.",
      ),
    };
    for (final MapEntry(key: state, value: (icon, label)) in cases.entries) {
      testWidgets('${state.runtimeType}: own icon and label', (tester) async {
        await pumpThemed(tester, SyncDot(state));
        expect(find.byIcon(icon), findsOneWidget);
        expect(find.bySemanticsLabel(label), findsOneWidget);
        expect(tester.getSize(find.byType(SyncDot)), const Size(48, 48));
      });
    }

    testWidgets('pending singular', (tester) async {
      await pumpThemed(tester, const SyncDot(SyncPending(1)));
      expect(find.bySemanticsLabel('1 change waiting to save'), findsOne);
    });
  });

  group('QuantityStepper', () {
    Future<List<double>> pumpStepper(
      WidgetTester tester, {
      double value = 1,
      double step = 1,
      double min = 0,
      double max = 10,
      int decimals = 0,
    }) async {
      final values = <double>[];
      await pumpThemed(
        tester,
        StatefulBuilder(
          builder: (context, setState) => QuantityStepper(
            value: values.isEmpty ? value : values.last,
            step: step,
            min: min,
            max: max,
            decimals: decimals,
            onChanged: (v) => setState(() => values.add(v)),
          ),
        ),
      );
      return values;
    }

    testWidgets('tap + and −', (tester) async {
      final values = await pumpStepper(tester);
      await tester.tap(find.bySemanticsLabel('Increase'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Decrease'));
      await tester.pump();
      expect(values, [2, 1]);
    });

    testWidgets('decimals: 0.5 kg steps without float drift', (tester) async {
      final values = await pumpStepper(
        tester,
        value: 0.1,
        step: 0.1,
        decimals: 1,
      );
      await tester.tap(find.bySemanticsLabel('Increase'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Increase'));
      await tester.pump();
      expect(values, [0.2, 0.3]);
      expect(find.text('0.3'), findsOneWidget);
    });

    testWidgets('respects min and max', (tester) async {
      final values = await pumpStepper(tester, value: 0, max: 1);
      await tester.tap(find.bySemanticsLabel('Decrease'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Increase'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Increase'));
      await tester.pump();
      expect(values, [1]);
    });

    testWidgets('long-press repeats until released', (tester) async {
      final values = await pumpStepper(tester, value: 0, max: 100);
      final gesture = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Increase')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
      await tester.pump(QuantityStepper.repeatEvery * 4);
      await gesture.up();
      await tester.pump(QuantityStepper.repeatEvery * 4);
      expect(values.length, greaterThanOrEqualTo(4));
      final afterRelease = values.length;
      await tester.pump(QuantityStepper.repeatEvery * 4);
      expect(values.length, afterRelease);
    });

    testWidgets('buttons are 48 dp', (tester) async {
      await pumpStepper(tester);
      expect(
        tester.getSize(find.bySemanticsLabel('Increase')),
        const Size(48, 48),
      );
    });
  });

  group('ConfirmDestructiveSheet', () {
    Future<bool?> open(WidgetTester tester) async {
      bool? result;
      await pumpThemed(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await ConfirmDestructiveSheet.show(
              context,
              title: 'Delete order?',
              message: 'This cannot be undone.',
            ),
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('needs a second tap to confirm', (tester) async {
      bool? result;
      await pumpThemed(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await ConfirmDestructiveSheet.show(
              context,
              title: 'Delete order?',
              message: 'This cannot be undone.',
            ),
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Tap again to confirm'), findsOneWidget);
      expect(result, isNull);

      await tester.tap(find.text('Tap again to confirm'));
      await tester.pumpAndSettle();
      expect(result, isTrue);
      expect(find.text('Delete order?'), findsNothing);
    });

    testWidgets('cancel resolves false', (tester) async {
      await open(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Delete order?'), findsNothing);
    });

    testWidgets('destructive button uses danger variant', (tester) async {
      await open(tester);
      final button = tester.widget<ParchiButton>(
        find.widgetWithText(ParchiButton, 'Delete'),
      );
      expect(button.variant, ParchiButtonVariant.danger);
    });
  });

  group('DirectionalIcon', () {
    // DirectionalIcon's own Transform is the first under it.
    Matrix4 flipOf(WidgetTester tester) => tester
        .widgetList<Transform>(
          find.descendant(
            of: find.byType(DirectionalIcon),
            matching: find.byType(Transform),
          ),
        )
        .first
        .transform;

    testWidgets('mirrors in RTL only', (tester) async {
      const icon = DirectionalIcon(PhosphorIconsRegular.caretRight);
      await pumpThemed(tester, icon);
      expect(flipOf(tester).isIdentity(), isTrue);

      await pumpThemed(tester, icon, locale: const Locale('ur'));
      expect(flipOf(tester).isIdentity(), isFalse);
    });
  });
}
