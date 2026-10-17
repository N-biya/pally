import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/generated/app_localizations_en.dart';
import 'package:parchi/core/models/order_enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';
import 'package:parchi/core/widgets/payment_tag.dart';
import 'package:parchi/core/widgets/status_stamp.dart';

import '../../helpers/pump_widget.dart';
import '../../helpers/sample_slip.dart';

void main() {
  group('formatTimeWindow', () {
    test('same period shares the suffix', () {
      expect(formatTimeWindow(sampleStart, sampleEnd, 'en'), '4–6 pm');
    });
    test('crossing noon keeps both suffixes', () {
      expect(
        formatTimeWindow(
          DateTime.utc(2026, 10, 17, 6),
          DateTime.utc(2026, 10, 17, 8),
          'en',
        ),
        '11 am–1 pm',
      );
    });
    test('no end is a single time', () {
      expect(formatTimeWindow(sampleStart, null, 'en'), '4 pm');
    });
  });

  group('MoneyText', () {
    testWidgets('formats, is LTR in Urdu, and reads as rupees', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        const MoneyText(480000),
        locale: const Locale('ur'),
      );
      expect(find.text('Rs 4,800'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('Rs 4,800'))),
        TextDirection.ltr,
      );
      expect(find.bySemanticsLabel('4,800 روپے'), findsOneWidget);
    });

    testWidgets('tones map to tokens', (tester) async {
      for (final (tone, pick) in [
        (MoneyTone.neutral, (AppTokens t) => t.ink),
        (MoneyTone.due, (AppTokens t) => t.stamp),
        (MoneyTone.paid, (AppTokens t) => t.success),
      ]) {
        await pumpThemed(tester, MoneyText(100, tone: tone));
        final text = tester.widget<Text>(find.text('Rs 1'));
        final t = tester.element(find.text('Rs 1')).tokens;
        expect(text.style!.color, pick(t), reason: tone.name);
        expect(
          text.style!.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );
      }
    });
  });

  group('StatusStamp', () {
    final en = {
      OrderStatus.newOrder: 'NEW',
      OrderStatus.confirmed: 'CONFIRMED',
      OrderStatus.preparing: 'PREPARING',
      OrderStatus.ready: 'READY',
      OrderStatus.outForDelivery: 'ON THE WAY',
      OrderStatus.delivered: 'DELIVERED',
      OrderStatus.cancelled: 'CANCELLED',
    };
    for (final MapEntry(key: status, value: label) in en.entries) {
      testWidgets('${status.name}: uppercase EN label', (tester) async {
        await pumpThemed(tester, StatusStamp(status));
        expect(find.text(label), findsOneWidget);
      });
    }

    testWidgets('Urdu labels are not uppercased', (tester) async {
      await pumpThemed(
        tester,
        const StatusStamp(OrderStatus.delivered),
        locale: const Locale('ur'),
      );
      expect(find.text('پہنچ گیا'), findsOneWidget);
    });

    testWidgets('cancelled is struck through in inkMuted', (tester) async {
      await pumpThemed(tester, const StatusStamp(OrderStatus.cancelled));
      final text = tester.widget<Text>(find.text('CANCELLED'));
      final t = tester.element(find.text('CANCELLED')).tokens;
      expect(text.style!.decoration, TextDecoration.lineThrough);
      expect(text.style!.color, t.inkMuted);
    });

    testWidgets('rests at −3° and presses on status change', (tester) async {
      double angle() {
        final transform = tester
            .widgetList<Transform>(
              find.descendant(
                of: find.byType(StatusStamp),
                matching: find.byType(Transform),
              ),
            )
            .first;
        final m = transform.transform.storage;
        return -math.atan2(m[1], m[0]);
      }

      await pumpThemed(tester, const StatusStamp(OrderStatus.confirmed));
      expect(angle(), closeTo(StatusStamp.restAngle.abs(), 0.001));

      await pumpThemed(
        tester,
        const StatusStamp(OrderStatus.preparing),
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 10));
      expect(angle(), greaterThan(StatusStamp.restAngle.abs() + 0.01));
      await tester.pumpAndSettle();
      expect(angle(), closeTo(StatusStamp.restAngle.abs(), 0.001));
    });

    testWidgets('reduced motion only fades', (tester) async {
      await pumpThemed(
        tester,
        const StatusStamp(OrderStatus.ready, pressOnMount: true),
        reduceMotion: true,
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 10));
      final transforms = find.descendant(
        of: find.byType(StatusStamp),
        matching: find.byType(Transform),
      );
      expect(transforms, findsNothing);
      expect(
        find.descendant(
          of: find.byType(StatusStamp),
          matching: find.byType(Opacity),
        ),
        findsOneWidget,
      );
      await tester.pumpAndSettle();
    });
  });

  group('PaymentTag', () {
    final labels = {
      PaymentStatus.unpaid: 'Unpaid',
      PaymentStatus.partial: 'Partly paid',
      PaymentStatus.paid: 'Paid',
      PaymentStatus.overpaid: 'Overpaid',
    };
    for (final MapEntry(key: status, value: label) in labels.entries) {
      testWidgets('${status.name} has a text label', (tester) async {
        await pumpThemed(tester, PaymentTag(status));
        expect(find.text(label), findsOneWidget);
      });
    }
  });

  group('ParchiSlip', () {
    testWidgets('compact shows two items and "+N more"', (tester) async {
      await pumpThemed(tester, ParchiSlip(data: sampleSlip()));
      expect(find.textContaining('Chocolate cake'), findsOneWidget);
      expect(find.textContaining('Cupcakes'), findsOneWidget);
      expect(find.textContaining('Brownies'), findsNothing);
      expect(find.text('+1 more'), findsOneWidget);
      expect(find.text('CONFIRMED'), findsOneWidget);
      expect(find.text('Rs 4,800'), findsOneWidget);
      expect(find.text('Rs 2,800'), findsOneWidget);
      expect(find.byType(PaymentTag), findsNothing);
    });

    testWidgets('full shows every item and the payment tag', (tester) async {
      await pumpThemed(
        tester,
        ParchiSlip(data: sampleSlip(), variant: SlipVariant.full),
      );
      expect(find.textContaining('Brownies'), findsOneWidget);
      expect(find.text('+1 more'), findsNothing);
      expect(find.text('Partly paid'), findsOneWidget);
    });

    testWidgets('receipt adds business name and thanks', (tester) async {
      await pumpThemed(
        tester,
        ParchiSlip(
          data: sampleSlip(),
          variant: SlipVariant.receipt,
          businessName: 'Sweet Tooth Bakes',
        ),
      );
      expect(find.text('Sweet Tooth Bakes'), findsOneWidget);
      expect(find.text('Thank you!'), findsOneWidget);
    });

    testWidgets('merged semantics label matches FE §3.1', (tester) async {
      await pumpThemed(tester, ParchiSlip(data: sampleSlip(), onTap: () {}));
      expect(
        find.bySemanticsLabel(
          'Order 1024, Ayesha Khan, Saturday 17 October 4 pm to 6 pm, '
          'Confirmed, total 4,800 rupees, 2,800 due',
        ),
        findsOneWidget,
      );
    });

    test('semantics mentions overdue', () {
      final label = slipSemanticsLabel(
        sampleSlip(overdue: true),
        AppLocalizationsEn(),
      );
      expect(label, endsWith('Overdue'));
    });

    testWidgets('tap and long-press callbacks', (tester) async {
      var taps = 0;
      var longs = 0;
      await pumpThemed(
        tester,
        ParchiSlip(
          data: sampleSlip(),
          onTap: () => taps++,
          onLongPress: () => longs++,
        ),
      );
      await tester.tap(find.byType(ParchiSlip));
      await tester.longPress(find.byType(ParchiSlip));
      expect((taps, longs), (1, 1));
    });
  });
}
