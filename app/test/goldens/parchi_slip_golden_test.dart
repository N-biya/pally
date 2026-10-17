@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/models/order_enums.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';

import '../helpers/fonts.dart';
import '../helpers/pump_widget.dart';
import '../helpers/sample_slip.dart';

/// DS-07: slip in light/dark × LTR/RTL. Update with
/// `./tool/dev.ps1 goldens`.
void main() {
  setUpAll(loadAppFonts);

  Future<void> golden(
    WidgetTester tester,
    String name,
    Widget slip, {
    Brightness brightness = Brightness.light,
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = const Size(400, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      Padding(
        padding: const EdgeInsetsDirectional.all(16),
        child: RepaintBoundary(key: const ValueKey('slip'), child: slip),
      ),
      brightness: brightness,
      locale: locale,
    );
    await expectLater(
      find.byKey(const ValueKey('slip')),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  for (final brightness in Brightness.values) {
    testWidgets('slip ${brightness.name} LTR', (tester) async {
      await golden(
        tester,
        'slip_${brightness.name}_ltr',
        ParchiSlip(data: sampleSlip()),
        brightness: brightness,
      );
    });

    testWidgets('slip ${brightness.name} RTL', (tester) async {
      await golden(
        tester,
        'slip_${brightness.name}_rtl',
        ParchiSlip(
          data: sampleSlip(customerName: 'عائشہ خان', place: 'ڈی ایچ اے فیز 5'),
        ),
        brightness: brightness,
        locale: const Locale('ur'),
      );
    });
  }

  testWidgets('slip overdue', (tester) async {
    await golden(
      tester,
      'slip_overdue',
      ParchiSlip(data: sampleSlip(overdue: true, status: OrderStatus.ready)),
    );
  });

  testWidgets('slip receipt', (tester) async {
    await golden(
      tester,
      'slip_receipt',
      ParchiSlip(
        data: sampleSlip(),
        variant: SlipVariant.receipt,
        businessName: 'Sweet Tooth Bakes',
      ),
    );
  });
}
