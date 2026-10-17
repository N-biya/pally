import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/whatsapp_button.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../helpers/pump_widget.dart';

void main() {
  group('ParchiButton', () {
    for (final variant in ParchiButtonVariant.values) {
      testWidgets('${variant.name}: 52 high and tappable', (tester) async {
        var taps = 0;
        await pumpThemed(
          tester,
          ParchiButton(
            label: 'Save',
            variant: variant,
            onPressed: () => taps++,
          ),
        );
        expect(tester.getSize(find.byType(ParchiButton)).height, 52);
        await tester.tap(find.text('Save'));
        expect(taps, 1);
      });
    }

    testWidgets('disabled ignores taps', (tester) async {
      await pumpThemed(
        tester,
        const ParchiButton(label: 'Save', onPressed: null),
      );
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);
    });

    testWidgets('loading keeps width, shows spinner, ignores taps', (
      tester,
    ) async {
      var taps = 0;
      Widget build({required bool loading}) => ParchiButton(
        label: 'Save order',
        loading: loading,
        onPressed: () => taps++,
      );

      await pumpThemed(tester, build(loading: false));
      final idleWidth = tester.getSize(find.byType(ParchiButton)).width;

      await pumpThemed(tester, build(loading: true), settle: false);
      expect(tester.getSize(find.byType(ParchiButton)).width, idleWidth);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(ParchiButton), warnIfMissed: false);
      expect(taps, 0);
    });

    testWidgets('stamp variant uses stamp tokens', (tester) async {
      await pumpThemed(
        tester,
        ParchiButton(
          label: 'Mark paid',
          variant: ParchiButtonVariant.stamp,
          onPressed: () {},
        ),
      );
      final ctx = tester.element(find.byType(ParchiButton));
      final style = tester
          .widget<FilledButton>(find.byType(FilledButton))
          .style!;
      expect(style.backgroundColor!.resolve({}), ctx.tokens.stamp);
      expect(style.foregroundColor!.resolve({}), ctx.tokens.onStamp);
    });
  });

  group('ParchiInput', () {
    testWidgets('label above, helper text', (tester) async {
      await pumpThemed(
        tester,
        const ParchiInput(label: 'Name', helper: 'As customers know you'),
      );
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('As customers know you'), findsOneWidget);
      final labelY = tester.getTopLeft(find.text('Name')).dy;
      final fieldY = tester.getTopLeft(find.byType(TextField)).dy;
      expect(labelY, lessThan(fieldY));
    });

    testWidgets('error replaces helper and adds an icon', (tester) async {
      await pumpThemed(
        tester,
        const ParchiInput(
          label: 'Phone',
          helper: 'helper',
          error: 'Enter 10 digits',
        ),
      );
      expect(find.text('Enter 10 digits'), findsOneWidget);
      expect(find.text('helper'), findsNothing);
      expect(find.byIcon(PhosphorIconsRegular.warningCircle), findsOneWidget);
    });

    testWidgets('+92 prefix stays LTR in Urdu', (tester) async {
      await pumpThemed(
        tester,
        const ParchiInput(label: 'فون', prefixText: '+92', forceLtr: true),
        locale: const Locale('ur'),
      );
      final prefix = tester.widget<Text>(find.text('+92'));
      expect(prefix.textDirection, TextDirection.ltr);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.textDirection, TextDirection.ltr);
    });

    testWidgets('typing calls onChanged', (tester) async {
      String? value;
      await pumpThemed(
        tester,
        ParchiInput(label: 'Name', onChanged: (v) => value = v),
      );
      await tester.enterText(find.byType(TextField), 'Ayesha');
      expect(value, 'Ayesha');
    });
  });

  group('WhatsAppButton', () {
    testWidgets('outlined, default label, WhatsApp icon', (tester) async {
      var taps = 0;
      await pumpThemed(tester, WhatsAppButton(onPressed: () => taps++));
      expect(find.byType(OutlinedButton), findsOneWidget);
      expect(find.text('Send on WhatsApp'), findsOneWidget);
      expect(find.byIcon(PhosphorIconsRegular.whatsappLogo), findsOneWidget);
      await tester.tap(find.byType(WhatsAppButton));
      expect(taps, 1);
    });

    testWidgets('Urdu label', (tester) async {
      await pumpThemed(
        tester,
        WhatsAppButton(onPressed: () {}),
        locale: const Locale('ur'),
      );
      expect(find.text('واٹس ایپ پر بھیجیں'), findsOneWidget);
    });
  });
}
