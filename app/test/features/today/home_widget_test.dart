import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/theme/presets.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/today/application/home_widget.dart';

import '../orders/orders_feed_test.dart' show ayesha, order, pay;

void main() {
  // Monday 19 Oct 2026, 13:00 in Karachi.
  final now = DateTime.utc(2026, 10, 19, 8);
  final today = DateTime.utc(2026, 10, 19);
  final light = ThemePreset.fallback.tokens(Brightness.light);
  final dark = ThemePreset.fallback.tokens(Brightness.dark);

  List<OrderEntry> sample() => joinOrders(
    [
      // 10:00 delivery is already past at 13:00; 14:00 is next.
      order('m', 1001, day: today, window: 600, customerId: 'c1'),
      order('a', 1002, day: today, window: 840, total: 200000),
      order('p', 1003, day: today, type: DeliveryType.pickup),
      order('t', 1007, day: today.add(const Duration(days: 1))),
    ],
    const [],
    [pay('m', 100000)],
    [ayesha],
  );

  Map<String, Object?> build({
    String locale = 'en',
    bool hideMoney = false,
    List<OrderEntry>? entries,
  }) => homeWidgetData(
    entries: entries ?? sample(),
    now: now,
    l10n: lookupAppLocalizations(Locale(locale)),
    light: light,
    dark: dark,
    hideMoney: hideMoney,
  );

  test("today's count, next upcoming delivery and cash to collect", () {
    final d = build();
    expect(d['day'], '2026-10-19');
    expect(d['count'], '3');
    expect(d['countLabel'], 'orders');
    expect(d['next'], 'Next delivery 2 pm');
    expect(d['collect'], 'Rs 3,000 to collect'); // m is paid
    expect(d['newOrder'], '+ New order');
    expect(d['rtl'], isFalse);
    expect((d['light']! as Map)['bg'], light.paperRaised.toARGB32());
    expect((d['dark']! as Map)['ink'], dark.ink.toARGB32());
  });

  test('no customer names or other personal data on the home screen', () {
    final text = build().values.whereType<String>().join(' ');
    expect(text, isNot(contains(ayesha.name)));
    expect(text, isNot(contains('House')));
  });

  test('app lock on: amount hidden', () {
    expect(build(hideMoney: true)['collect'], isNull);
  });

  test('nothing left to deliver', () {
    final d = build(entries: const []);
    expect(d['count'], '0');
    expect(d['next'], 'No deliveries left today');
    expect(d['collect'], isNull);
  });

  test('Urdu: translated and right-to-left', () {
    final d = build(locale: 'ur');
    expect(d['rtl'], isTrue);
    expect(d['newOrder'], '+ نیا آرڈر');
    expect(d['next'], contains('اگلی ڈیلیوری'));
  });
}
