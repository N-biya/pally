import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/generated/app_localizations.dart';
import 'package:parchi/core/l10n/generated/app_localizations_en.dart';
import 'package:parchi/core/l10n/generated/app_localizations_ur.dart';
import 'package:timezone/data/latest.dart' as tz_data;

void main() {
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting();
  });

  // 2026-10-17 11:00 UTC = Sat 17 Oct, 4:00 pm in Karachi (UTC+5).
  final satAfternoon = DateTime.utc(2026, 10, 17, 11);

  group('formatMoney', () {
    test('whole rupees with grouping, no decimals', () {
      expect(formatMoney(320000), 'Rs 3,200');
      expect(formatMoney(0), 'Rs 0');
      expect(formatMoney(123456700), 'Rs 1,234,567');
    });

    test('shows paisa only when present', () {
      expect(formatMoney(320050), 'Rs 3,200.50');
      expect(formatMoney(5), 'Rs 0.05');
    });

    test('negative amounts', () {
      expect(formatMoney(-20000), '-Rs 200');
    });
  });

  group('dates and times (Karachi)', () {
    test('formatDate English', () {
      expect(formatDate(satAfternoon, 'en'), 'Sat 17 Oct');
    });

    test('formatDate Urdu keeps Western digits', () {
      final ur = formatDate(satAfternoon, 'ur');
      expect(ur, contains('17'));
      expect(ur, isNot(contains('Sat')));
    });

    test('formatTime drops :00 and lowercases English', () {
      expect(formatTime(satAfternoon, 'en'), '4 pm');
      expect(
        formatTime(satAfternoon.add(const Duration(minutes: 30)), 'en'),
        '4:30 pm',
      );
    });

    test('uses Karachi day, not UTC day', () {
      // 20:00 UTC Sat = 01:00 Sun in Karachi.
      expect(formatDate(DateTime.utc(2026, 10, 17, 20), 'en'), 'Sun 18 Oct');
    });
  });

  group('relativeDayLabel', () {
    final AppLocalizations en = AppLocalizationsEn();
    final AppLocalizations ur = AppLocalizationsUr();

    test('today / tomorrow / yesterday / other', () {
      expect(relativeDayLabel(satAfternoon, en, now: satAfternoon), 'Today');
      expect(
        relativeDayLabel(
          satAfternoon.add(const Duration(days: 1)),
          en,
          now: satAfternoon,
        ),
        'Tomorrow',
      );
      expect(
        relativeDayLabel(
          satAfternoon.subtract(const Duration(days: 1)),
          en,
          now: satAfternoon,
        ),
        'Yesterday',
      );
      expect(
        relativeDayLabel(
          satAfternoon.add(const Duration(days: 3)),
          en,
          now: satAfternoon,
        ),
        'Tue 20 Oct',
      );
    });

    test('day boundary is midnight in Karachi', () {
      // 18:30 UTC Sat = 23:30 Sat Karachi; 19:30 UTC Sat = 00:30 Sun Karachi.
      final lateSat = DateTime.utc(2026, 10, 17, 18, 30);
      final earlySun = DateTime.utc(2026, 10, 17, 19, 30);
      expect(relativeDayLabel(earlySun, en, now: lateSat), 'Tomorrow');
    });

    test('Urdu labels', () {
      expect(relativeDayLabel(satAfternoon, ur, now: satAfternoon), 'آج');
    });
  });

  test('ltrIsolate wraps in LRI/PDI', () {
    final isolated = ltrIsolate('+92 300 1234567');
    expect(isolated.codeUnits.first, 0x2066);
    expect(isolated.codeUnits.last, 0x2069);
    expect(isolated.substring(1, isolated.length - 1), '+92 300 1234567');
  });
}
