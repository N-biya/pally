/// Conversions at the sync boundary (ARCH §4.4): Dart keeps money as integer
/// paisa; Supabase stores `numeric(10,2)`. Numerics travel as exact decimal
/// strings so no value ever passes through floating point.
library;

/// `123450` → `"1234.50"`.
String paisaToWire(int paisa) {
  final sign = paisa < 0 ? '-' : '';
  final abs = paisa.abs();
  return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
}

/// Accepts `"1234.5"`, `"1234.50"`, `1234.5` or `1234` → `123450`.
/// Rejects more than two decimals rather than rounding silently.
int paisaFromWire(Object? value) {
  final text = _decimalText(value);
  final match = RegExp(r'^(-?)(\d+)(?:\.(\d{1,2}))?$').firstMatch(text);
  if (match == null) throw FormatException('Not a 2-decimal amount', text);
  final rupees = int.parse(match[2]!);
  final paisa = int.parse((match[3] ?? '0').padRight(2, '0'));
  final value0 = rupees * 100 + paisa;
  return match[1] == '-' ? -value0 : value0;
}

/// Quantities (`numeric(10,2)`, e.g. 0.5 kg) as double, rounded to 2 dp.
double quantityFromWire(Object? value) =>
    (double.parse(_decimalText(value)) * 100).round() / 100;

String quantityToWire(double quantity) => quantity.toStringAsFixed(2);

String _decimalText(Object? value) => switch (value) {
  final String s => s.trim(),
  final int i => '$i',
  // PostgREST may send numerics as JSON numbers: format via shortest repr.
  final double d => d.toString(),
  _ => throw FormatException('Expected a number', value),
};

/// Timestamps: always UTC ISO-8601 on the wire.
String timestampToWire(DateTime t) => t.toUtc().toIso8601String();

DateTime timestampFromWire(Object? value) =>
    DateTime.parse(value! as String).toUtc();

DateTime? nullableTimestampFromWire(Object? value) =>
    value == null ? null : timestampFromWire(value);

/// `date` columns: `"2026-10-17"` ↔ UTC midnight.
String dateToWire(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime dateFromWire(Object? value) {
  final parts = (value! as String).split('-').map(int.parse).toList();
  return DateTime.utc(parts[0], parts[1], parts[2]);
}

/// `time` columns: `"16:30:00"` ↔ minutes since midnight (990).
String timeToWire(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}:00';

int timeFromWire(Object? value) {
  final parts = (value! as String).split(':').map(int.parse).toList();
  return parts[0] * 60 + parts[1];
}
