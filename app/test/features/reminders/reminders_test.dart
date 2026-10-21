import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/l10n/generated/app_localizations.dart';
import 'package:parchi/core/l10n/generated/app_localizations_en.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/notifications/notifications.dart';
import 'package:parchi/features/reminders/order_reminders.dart';
import 'package:parchi/features/reminders/summaries.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../helpers/sample_models.dart';

class _FakeNotifications extends AppNotifications {
  final scheduled = <int, tz.TZDateTime>{};
  final cancelled = <int>[];

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    scheduled.remove(id);
  }

  @override
  Future<void> schedule({
    required int id,
    required tz.TZDateTime at,
    required NotifyChannel channel,
    required AppLocalizations l10n,
    required String title,
    required String body,
    String? route,
  }) async => scheduled[id] = at;
}

void main() {
  late tz.Location karachi;
  final l10n = AppLocalizationsEn();

  setUpAll(() {
    tz_data.initializeTimeZones();
    karachi = tz.getLocation('Asia/Karachi');
  });

  test('nextAt picks today if still ahead, else tomorrow', () {
    final morning = tz.TZDateTime(karachi, 2026, 10, 21, 7);
    expect(nextAt(8 * 60, morning), tz.TZDateTime(karachi, 2026, 10, 21, 8));
    final late = tz.TZDateTime(karachi, 2026, 10, 31, 9);
    expect(nextAt(8 * 60, late), tz.TZDateTime(karachi, 2026, 11, 1, 8));
  });

  test('morning summary counts open orders and money to collect', () {
    final o = minimalOrder().copyWith(totalPaisa: 300000);
    final text = morningText([
      (order: o, paidPaisa: 100000),
      (order: o.copyWith(id: 'x', totalPaisa: 150000), paidPaisa: 150000),
      (order: o.copyWith(id: 'c', status: OrderStatus.cancelled), paidPaisa: 0),
    ], l10n)!;
    expect(text.body, '2 orders today  ·  Rs 2,000 to collect');
    expect(morningText(const [], l10n), isNull);
  });

  test('evening summary lists unconfirmed and no-advance orders', () {
    final o = minimalOrder().copyWith(totalPaisa: 300000);
    final text = eveningText([
      (order: o, paidPaisa: 0),
      (order: o.copyWith(status: OrderStatus.confirmed), paidPaisa: 50000),
    ], l10n)!;
    expect(text.title, 'Tomorrow: 2 orders');
    expect(text.body, '1 not confirmed  ·  1 without advance');
    expect(
      eveningText([
        (order: o.copyWith(status: OrderStatus.confirmed), paidPaisa: 1),
      ], l10n),
      isNull,
    );
  });

  group('pre-window reminders', () {
    late _FakeNotifications n;
    late OrderReminders reminders;
    final order = minimalOrder().copyWith(
      orderNumber: 1024,
      deliveryDate: DateTime(2026, 10, 22),
      windowStart: 16 * 60,
      windowEnd: 18 * 60,
    );
    final id = OrderReminders.idFor(order);

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      n = _FakeNotifications();
      final prefs = await SharedPreferences.getInstance();
      reminders = OrderReminders(
        () => prefs,
        notifications: n,
        now: () => DateTime.utc(2026, 10, 21, 6),
      );
    });

    test('booked 2 hours before the window', () async {
      await reminders.sync(order);
      expect(n.scheduled[id], tz.TZDateTime(karachi, 2026, 10, 22, 14));
    });

    test('dropped when Ready, cancelled or deleted', () async {
      for (final o in [
        order.copyWith(status: OrderStatus.ready),
        order.copyWith(status: OrderStatus.cancelled),
        order.copyWith(deletedAt: DateTime.utc(2026)),
      ]) {
        await reminders.sync(order);
        await reminders.sync(o);
        expect(n.scheduled, isEmpty);
      }
    });

    test('rescheduling moves it; past windows are skipped', () async {
      await reminders.sync(order);
      await reminders.sync(
        order.copyWith(deliveryDate: DateTime(2026, 10, 25)),
      );
      expect(n.scheduled[id], tz.TZDateTime(karachi, 2026, 10, 25, 14));
      await reminders.sync(order.copyWith(deliveryDate: DateTime(2026, 10, 2)));
      expect(n.scheduled, isEmpty);
    });
  });
}
