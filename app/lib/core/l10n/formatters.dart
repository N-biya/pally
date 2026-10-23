import 'package:intl/intl.dart';
import 'package:parchi/core/config/constants.dart';
import 'package:parchi/core/l10n/generated/app_localizations.dart';
import 'package:timezone/timezone.dart' as tz;

/// Locale-aware formatting (FE §9). Every date/time is shown in the business
/// timezone (Asia/Karachi), whatever the phone's zone. Digits are always
/// Western, in both English and Urdu (FE §2.4).
///
/// Requires timezone data and intl date symbols to be loaded; `bootstrap()`
/// and `GlobalMaterialLocalizations` do both.

/// `Rs 3,200`, or `Rs 3,200.50` when there are paisa. Money is integer paisa.
String formatMoney(int paisa) =>
    '${paisa < 0 ? '-' : ''}Rs ${formatAmount(paisa.abs())}';

/// The number part only: `3,200` or `3,200.50` (for spoken labels).
String formatAmount(int paisa) {
  final abs = paisa.abs();
  final rupees = NumberFormat('#,##0', 'en').format(abs ~/ 100);
  final cents = abs % 100;
  final amount = cents == 0
      ? rupees
      : '$rupees.${cents.toString().padLeft(2, '0')}';
  return '${paisa < 0 ? '-' : ''}$amount';
}

/// `Sat 18 Oct` (English) / `ہفتہ 18 اکتوبر` (Urdu).
String formatDate(DateTime when, String locale) =>
    DateFormat('EEE d MMM', locale).format(_karachi(when));

/// `Saturday 17 October` — for screen-reader labels.
String formatDateLong(DateTime when, String locale) =>
    DateFormat('EEEE d MMMM', locale).format(_karachi(when));

/// `4–6 pm`, `11 am–1 pm`; a single time when [end] is null.
///
/// Urdu results are LTR-isolated (FE §6): in an RTL line "10 AM–12 PM"
/// would otherwise reorder to "AM–12 PM 10".
String formatTimeWindow(DateTime start, DateTime? end, String locale) {
  if (end == null) return formatTime(start, locale);
  final s = _plainTime(start, locale);
  final e = _plainTime(end, locale);
  final samePeriod = (_karachi(start).hour < 12) == (_karachi(end).hour < 12);
  if (locale.startsWith('en') && samePeriod) {
    return '${s.replaceAll(RegExp(r' [ap]m$'), '')}–$e';
  }
  return _isolateRtl('$s–$e', locale);
}

/// `4 pm` / `4:30 pm` (English); Urdu uses its own day-period marker.
String formatTime(DateTime when, String locale) =>
    _isolateRtl(_plainTime(when, locale), locale);

String _plainTime(DateTime when, String locale) {
  final local = _karachi(when);
  final pattern = local.minute == 0 ? 'h a' : 'h:mm a';
  final text = DateFormat(pattern, locale).format(local);
  return locale.startsWith('en') ? text.toLowerCase() : text;
}

String _isolateRtl(String text, String locale) =>
    locale.startsWith('ur') ? ltrIsolate(text) : text;

/// "Today" / "Tomorrow" / "Yesterday", else [formatDate]. Compares calendar
/// days in Karachi; [now] defaults to the current time.
String relativeDayLabel(
  DateTime when,
  AppLocalizations l10n, {
  DateTime? now,
}) {
  final day = karachiDay(when);
  final today = karachiDay(now ?? DateTime.now());
  return switch (day.difference(today).inDays) {
    0 => l10n.dayToday,
    1 => l10n.dayTomorrow,
    -1 => l10n.dayYesterday,
    _ => formatDate(when, l10n.localeName),
  };
}

/// The Karachi calendar date of [when], as a UTC midnight (DST-free maths).
DateTime karachiDay(DateTime when) {
  final k = _karachi(when);
  return DateTime.utc(k.year, k.month, k.day);
}

tz.TZDateTime _karachi(DateTime when) =>
    tz.TZDateTime.from(when, tz.getLocation(businessTimeZone));

/// Wraps [text] in Unicode LTR isolation (LRI … PDI) so numbers, phones,
/// order numbers and URLs read correctly inside Urdu sentences (FE §6).
String ltrIsolate(String text) => '$_lri$text$_pdi';

final _lri = String.fromCharCode(0x2066);
final _pdi = String.fromCharCode(0x2069);
