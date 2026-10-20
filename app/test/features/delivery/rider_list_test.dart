import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/l10n/generated/app_localizations.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/utils/share.dart';
import 'package:parchi/features/delivery/application/delivery_list.dart';
import 'package:parchi/features/delivery/application/rider_list.dart';
import 'package:parchi/features/delivery/presentation/rider_share_bar.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import 'delivery_list_test.dart' show day, entry;

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final sections = deliverySections([
    entry(
      1024,
      start: 600,
      end: 720,
      paid: 20000,
      maps: 'https://maps.app.goo.gl/x',
    ),
    entry(1025, start: 600, end: 720, status: OrderStatus.delivered),
    entry(1026, paid: 100000, address: null, phone: null),
    entry(1027, type: DeliveryType.pickup),
  ]);

  test('rider text: windows, contact, address, maps, collect', () {
    final text = riderListText(day, sections, en);
    expect(text, startsWith('Deliveries · Tue 20 Oct\n\n'));
    expect(
      text,
      contains(
        '#1024 Customer 1024 · 0300 1234567\n'
        'House 12, DHA\n'
        'https://maps.app.goo.gl/x\n'
        'Collect Rs 800',
      ),
    );
    expect(text, contains('Any time\n\n#1026 Customer 1026\nPaid'));
    expect(text, isNot(contains('#1025'))); // delivered
    expect(text, isNot(contains('#1027'))); // pickup
  });

  test('rider text in Urdu', () {
    final ur = lookupAppLocalizations(const Locale('ur'));
    expect(riderListText(day, sections, ur), contains('ڈیلیوریاں'));
  });

  testWidgets('send list to rider opens the share sheet', (tester) async {
    final shared = <String?>[];
    await pumpRouted(
      tester,
      Scaffold(
        bottomNavigationBar: RiderShareBar(day: day, sections: sections),
      ),
      overrides: [
        ...await appOverrides(),
        sharerProvider.overrideWithValue(({text, files = const []}) async {
          shared.add(text);
        }),
      ],
    );
    await tester.tap(find.text('Send list to rider'));
    await tester.pump();
    expect(shared.single, startsWith('Deliveries · Tue 20 Oct'));
  });
}
