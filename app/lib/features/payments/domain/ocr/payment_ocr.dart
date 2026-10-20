import 'package:parchi/core/models/enums.dart';

/// How sure a parser is about one value (maps to `AiField` highlights).
enum OcrConfidence { high, medium, low }

/// One value read from a screenshot, with its confidence and the line it
/// came from (shown by the field's info button).
typedef OcrValue<T> = ({T value, OcrConfidence confidence, String source});

/// Which app or channel produced the screenshot.
enum OcrProvider { jazzcash, easypaisa, bank, generic }

/// What the screenshot says (ARCH §7). Any value may be missing.
class PaymentOcr {
  const PaymentOcr({
    required this.provider,
    this.amountPaisa,
    this.transactionRef,
    this.paidAt,
    this.method,
  });

  final OcrProvider provider;
  final OcrValue<int>? amountPaisa;
  final OcrValue<String>? transactionRef;

  /// UTC instant (screenshots show Karachi time).
  final OcrValue<DateTime>? paidAt;
  final OcrValue<PaymentMethod>? method;

  bool get isEmpty =>
      amountPaisa == null && transactionRef == null && paidAt == null;
}

const _months = {
  'jan': 1,
  'feb': 2,
  'mar': 3,
  'apr': 4,
  'may': 5,
  'jun': 6,
  'jul': 7,
  'aug': 8,
  'sep': 9,
  'oct': 10,
  'nov': 11,
  'dec': 12,
};

/// Reads amount, transaction ID, date/time and method from OCR text of a
/// JazzCash, Easypaisa, bank (Raast / IBFT) or unknown receipt (ARCH §7).
PaymentOcr parsePaymentText(String text) {
  final lines = [
    for (final l in text.split(RegExp(r'[\r\n]+')))
      if (l.trim().isNotEmpty) l.trim(),
  ];
  final lower = text.toLowerCase();
  final provider = lower.contains('jazzcash') || lower.contains('jazz cash')
      ? OcrProvider.jazzcash
      : lower.contains('easypaisa') || lower.contains('easy paisa')
      ? OcrProvider.easypaisa
      : RegExp(
          r'\b(raast|ibft|stan|rrn|funds transfer|bank)\b',
        ).hasMatch(lower)
      ? OcrProvider.bank
      : OcrProvider.generic;
  final known = provider != OcrProvider.generic;

  return PaymentOcr(
    provider: provider,
    amountPaisa: _amount(lines, known: known),
    transactionRef: _reference(lines, known: known),
    paidAt: _when(lines),
    method: switch (provider) {
      OcrProvider.jazzcash => (
        value: PaymentMethod.jazzcash,
        confidence: OcrConfidence.high,
        source: 'JazzCash',
      ),
      OcrProvider.easypaisa => (
        value: PaymentMethod.easypaisa,
        confidence: OcrConfidence.high,
        source: 'Easypaisa',
      ),
      OcrProvider.bank => (
        value: PaymentMethod.bankTransfer,
        confidence: OcrConfidence.medium,
        source: 'Bank',
      ),
      OcrProvider.generic => null,
    },
  );
}

// "Rs. 2,000.00", "PKR 2000", "Rs2,000", "2,000.00 PKR".
final _money = RegExp(
  r'(?:(?:rs\.?|pkr)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?))|(?:([0-9][0-9,]*(?:\.[0-9]{1,2})?)\s*(?:pkr|rs\.?)(?![a-z]))',
  caseSensitive: false,
);
final _bareNumber = RegExp(r'^[0-9][0-9,]*(?:\.[0-9]{1,2})?$');

// Lines whose amounts are not the payment.
final _notThePayment = RegExp(
  r'\b(fees?|charges?|balance|tax|fed|commission|limit|cashback|rewards?)\b',
  caseSensitive: false,
);
final _amountLabel = RegExp(
  r'\b(amount|total|sent|paid|transferred|received)\b',
  caseSensitive: false,
);

int? _paisa(String raw) {
  final v = double.tryParse(raw.replaceAll(',', ''));
  if (v == null || v <= 0 || v > 10000000) return null;
  return (v * 100).round();
}

/// A labelled amount ("Amount Rs. 2,000" or "Amount" then "Rs 2,000")
/// first; else the largest currency amount not on a fee/balance line.
OcrValue<int>? _amount(List<String> lines, {required bool known}) {
  for (var i = 0; i < lines.length; i++) {
    final l = lines[i];
    if (!_amountLabel.hasMatch(l) || _notThePayment.hasMatch(l)) continue;
    for (final candidate in [l, if (i + 1 < lines.length) lines[i + 1]]) {
      if (candidate != l && _notThePayment.hasMatch(candidate)) continue;
      final m = _money.firstMatch(candidate);
      final raw =
          m?.group(1) ??
          m?.group(2) ??
          (candidate != l && _bareNumber.hasMatch(candidate)
              ? candidate
              : null);
      final p = raw == null ? null : _paisa(raw);
      if (p != null) {
        return (
          value: p,
          confidence: known ? OcrConfidence.high : OcrConfidence.medium,
          source: candidate == l ? l : '$l $candidate',
        );
      }
    }
  }
  OcrValue<int>? best;
  for (final l in lines) {
    if (_notThePayment.hasMatch(l)) continue;
    for (final m in _money.allMatches(l)) {
      final p = _paisa(m.group(1) ?? m.group(2)!);
      if (p != null && (best == null || p > best.value)) {
        best = (
          value: p,
          confidence: known ? OcrConfidence.medium : OcrConfidence.low,
          source: l,
        );
      }
    }
  }
  return best;
}

// Transaction-ID labels, most specific first: a receipt can show several
// (e.g. "Raast ID" is the payee's alias, "STAN" a terminal counter).
final _refLabels = [
  RegExp(
    r'(transaction\s*id|trx\.?\s*id|tid|txn\s*id|transaction\s*(?:no|number|ref(?:erence)?))\s*[:#.\-]?\s*',
    caseSensitive: false,
  ),
  RegExp(r'\brrn\b\s*[:#.\-]?\s*', caseSensitive: false),
  RegExp(
    r'(reference\s*(?:no|number|id)?|ref\.?\s*(?:no|#)?)\s*[:#.\-]?\s*',
    caseSensitive: false,
  ),
  RegExp(r'\b(stan|tracking\s*id)\b\s*[:#.\-]?\s*', caseSensitive: false),
];
final _anyRefLabel = RegExp(
  r'transaction\s*id|trx\.?\s*id|\btid\b|txn\s*id|\brrn\b|reference|\bref\b|\bstan\b',
  caseSensitive: false,
);
final _refValue = RegExp(r'^([A-Za-z0-9][A-Za-z0-9\-]{5,23})\b');

/// An ID has at least 4 digits; words like "Successful" don't count.
bool _looksLikeId(String v) => RegExp(r'\d').allMatches(v).length >= 4;

/// The ID after the most specific label ("Transaction ID", "TID", "RRN",
/// "Reference"…), on the same line or the next; else the longest 8–20
/// character ID on a line mentioning "ID" or "Ref".
OcrValue<String>? _reference(List<String> lines, {required bool known}) {
  for (final label in _refLabels) {
    for (var i = 0; i < lines.length; i++) {
      final m = label.firstMatch(lines[i]);
      if (m == null) continue;
      final rest = lines[i].substring(m.end).trim();
      final next = i + 1 < lines.length ? lines[i + 1] : '';
      for (final candidate in [
        rest,
        // The next line, unless it carries its own label.
        if (!_anyRefLabel.hasMatch(next)) next,
      ]) {
        final v = _refValue.firstMatch(candidate)?.group(1);
        if (v != null && _looksLikeId(v)) {
          return (
            value: v,
            confidence: known ? OcrConfidence.high : OcrConfidence.medium,
            source: candidate == rest ? lines[i] : '${lines[i]} $candidate',
          );
        }
      }
    }
  }
  String? best;
  String? source;
  for (final l in lines) {
    if (!RegExp(r'\b(id|ref)\b', caseSensitive: false).hasMatch(l)) continue;
    for (final m in RegExp(r'\b[A-Za-z0-9]{8,20}\b').allMatches(l)) {
      final v = m.group(0)!;
      if (_looksLikeId(v) && v.length > (best?.length ?? 0)) {
        best = v;
        source = l;
      }
    }
  }
  return best == null
      ? null
      : (value: best, confidence: OcrConfidence.low, source: source!);
}

final _dateNamed = RegExp(
  r'\b(\d{1,2})[\s\-/]*([A-Za-z]{3,9})[\s\-/,]*(\d{4})\b',
);
final _dateNamedUs = RegExp(r'\b([A-Za-z]{3,9})\s+(\d{1,2}),?\s+(\d{4})\b');
final _dateIso = RegExp(r'\b(\d{4})-(\d{1,2})-(\d{1,2})\b');
final _dateDmy = RegExp(r'\b(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{2,4})\b');
final _time = RegExp(
  r'\b(\d{1,2}):(\d{2})(?::\d{2})?\s*([AaPp]\.?[Mm]\.?)?',
);

/// Date and time in Karachi; returned as UTC. Time defaults to noon.
OcrValue<DateTime>? _when(List<String> lines) {
  for (var i = 0; i < lines.length; i++) {
    final l = lines[i];
    final d = _date(l);
    if (d == null) continue;
    final next = i + 1 < lines.length ? lines[i + 1] : '';
    final t =
        _time.firstMatch(l.replaceFirst(_dateIso, '')) ??
        _time.firstMatch(next);
    var hour = 12;
    var minute = 0;
    if (t != null) {
      hour = int.parse(t.group(1)!);
      minute = int.parse(t.group(2)!);
      final ampm = t.group(3)?.toLowerCase().replaceAll('.', '');
      if (ampm == 'pm' && hour < 12) hour += 12;
      if (ampm == 'am' && hour == 12) hour = 0;
      if (hour > 23 || minute > 59) continue;
    }
    // Karachi is UTC+5 all year.
    final utc = DateTime.utc(
      d.$1,
      d.$2,
      d.$3,
      hour,
      minute,
    ).subtract(const Duration(hours: 5));
    return (
      value: utc,
      confidence: t == null ? OcrConfidence.medium : OcrConfidence.high,
      source: t == null || t.input == l ? l : '$l $next',
    );
  }
  return null;
}

(int, int, int)? _date(String l) {
  (int, int, int)? valid(int y, int m, int d) =>
      y >= 2000 && y <= 2100 && m >= 1 && m <= 12 && d >= 1 && d <= 31
      ? (y, m, d)
      : null;
  if (_dateIso.firstMatch(l) case final m?) {
    return valid(
      int.parse(m.group(1)!),
      int.parse(m.group(2)!),
      int.parse(m.group(3)!),
    );
  }
  if (_dateNamed.firstMatch(l) case final m?) {
    final month = _months[m.group(2)!.substring(0, 3).toLowerCase()];
    if (month != null) {
      return valid(int.parse(m.group(3)!), month, int.parse(m.group(1)!));
    }
  }
  if (_dateNamedUs.firstMatch(l) case final m?) {
    final month = _months[m.group(1)!.substring(0, 3).toLowerCase()];
    if (month != null) {
      return valid(int.parse(m.group(3)!), month, int.parse(m.group(2)!));
    }
  }
  if (_dateDmy.firstMatch(l) case final m?) {
    var y = int.parse(m.group(3)!);
    if (y < 100) y += 2000;
    // Pakistan writes day first.
    return valid(y, int.parse(m.group(2)!), int.parse(m.group(1)!));
  }
  return null;
}
