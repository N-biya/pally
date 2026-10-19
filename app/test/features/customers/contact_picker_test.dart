import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/utils/contact_picker.dart';
import 'package:parchi/features/customers/presentation/customer_edit_screen.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';

void main() {
  test('no READ_CONTACTS (or other bulk) permission in the app (SEC §7)', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    for (final p in [
      'READ_CONTACTS',
      'READ_SMS',
      'READ_EXTERNAL_STORAGE',
      'MANAGE_EXTERNAL_STORAGE',
      'SCHEDULE_EXACT_ALARM',
    ]) {
      expect(manifest.contains(p), isFalse, reason: p);
    }
  });

  Future<void> pump(WidgetTester tester, PickedContact? picked) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await pumpRouted(
      tester,
      const CustomerEditScreen(customerId: 'new'),
      overrides: [
        ...await appOverrides(),
        contactPickerProvider.overrideWithValue(() async => picked),
      ],
    );
  }

  String field(WidgetTester tester, int i) =>
      tester.widget<TextField>(find.byType(TextField).at(i)).controller!.text;

  testWidgets('fills name and normalized phone', (tester) async {
    await pump(tester, (name: 'Ayesha Khan', phone: '+923001234567'));
    await tester.tap(find.text('Pick from contacts'));
    await tester.pumpAndSettle();
    expect(field(tester, 0), 'Ayesha Khan');
    expect(field(tester, 1), '300 1234567');
  });

  testWidgets('a contact without a usable number says so', (tester) async {
    await pump(tester, (name: 'Landline Only', phone: null));
    await tester.tap(find.text('Pick from contacts'));
    await tester.pumpAndSettle();
    expect(field(tester, 0), 'Landline Only');
    expect(
      find.text('That contact has no usable phone number.'),
      findsOneWidget,
    );
  });

  testWidgets('backing out of the picker changes nothing', (tester) async {
    await pump(tester, null);
    await tester.tap(find.text('Pick from contacts'));
    await tester.pumpAndSettle();
    expect(field(tester, 0), isEmpty);
  });
}
