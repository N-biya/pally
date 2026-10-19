/// On-device pre-processing before AI reading (CAP-02, ARCH §6.2):
/// WhatsApp copy format → sender name hint + plain text; phone numbers →
/// `[[PHONE_n]]` tokens (the AI never sees them); 4,000-char cap.
///
/// Pure and deterministic: the same raw text always gives the same
/// tokens, so the mapping needn't be stored — it is rebuilt from the
/// draft's raw text when a result comes back.
library;

/// Text limit sent to the AI (SEC §5).
const int maxParseChars = 4000;

typedef Preprocessed = ({
  /// Cleaned, redacted, capped text for the AI.
  String text,

  /// The customer's WhatsApp name, when the copy format shows it.
  String? nameHint,

  /// Token → the original number as written.
  Map<String, String> phones,

  /// Cut to [maxParseChars]; the review screen says so.
  bool truncated,
});

// `[17/10, 4:12 pm] Ayesha Khan: …` / `[17/10/2026, 4:12:33 PM] …`
final _bracketed = RegExp(
  r'^‎?\[(\d{1,2}[/.]\d{1,2}(?:[/.]\d{2,4})?),\s*'
  r'(\d{1,2}:\d{2}(?::\d{2})?(?:\s?[apAP]\.?\s?[mM]\.?)?)\]\s*'
  r'([^:\n]{1,60}?):\s?(.*)$',
);

// `17/10/2026, 4:12 pm - Ayesha Khan: …` (Android export / copy)
final _dashed = RegExp(
  r'^‎?(\d{1,2}[/.]\d{1,2}[/.]\d{2,4}),?\s+'
  r'(\d{1,2}:\d{2}(?::\d{2})?(?:\s?[apAP]\.?\s?[mM]\.?)?)\s+[-–]\s+'
  r'([^:\n]{1,60}?):\s?(.*)$',
);

/// Digit runs that look like phone numbers: 10–13 digits, allowing
/// spaces, dashes, dots and brackets between them.
final _phoneLike = RegExp(r'(?<![\d+])\+?\(?\d[\d\s\-().]{8,18}\d(?!\d)');

/// Strips WhatsApp timestamps/senders. Returns the message lines and the
/// most frequent sender (null when none, or when it's a phone number).
({String text, String? sender}) stripWhatsApp(String raw) {
  final lines = raw.replaceAll('\r\n', '\n').split('\n');
  final out = <String>[];
  final senders = <String, int>{};
  var matched = false;
  for (final line in lines) {
    final m = _bracketed.firstMatch(line) ?? _dashed.firstMatch(line);
    if (m == null) {
      out.add(line); // plain text, or a continuation of the last message
      continue;
    }
    matched = true;
    final sender = m[3]!.trim();
    senders[sender] = (senders[sender] ?? 0) + 1;
    out.add(m[4]!);
  }
  if (!matched) return (text: raw.trim(), sender: null);
  String? best;
  for (final e in senders.entries) {
    if (best == null || e.value > senders[best]!) best = e.key;
  }
  // A saved-contact-less sender shows as a number: not a name.
  final isNumber = best != null && _isPhone(best);
  return (text: out.join('\n').trim(), sender: isNumber ? null : best);
}

bool _isPhone(String s) {
  final digits = s.replaceAll(RegExp(r'\D'), '');
  if (digits.length < 10 || digits.length > 13) return false;
  final t = s.trim();
  return t.startsWith('+') ||
      digits.startsWith('92') ||
      digits.startsWith('0') ||
      (digits.length == 10 && digits.startsWith('3'));
}

/// Replaces phone numbers with `[[PHONE_1]]`, `[[PHONE_2]]`… The same
/// number (same digits) always gets the same token.
({String text, Map<String, String> phones}) redactPhones(String text) {
  final byDigits = <String, String>{};
  final phones = <String, String>{};
  final out = text.replaceAllMapped(_phoneLike, (m) {
    final found = m[0]!;
    if (!_isPhone(found)) return found;
    var digits = found.replaceAll(RegExp(r'\D'), '');
    // 0300…, 92300…, +92300… are one number.
    if (digits.startsWith('92')) digits = digits.substring(2);
    if (digits.startsWith('0')) digits = digits.substring(1);
    final token = byDigits.putIfAbsent(digits, () {
      final t = '[[PHONE_${byDigits.length + 1}]]';
      phones[t] = found.trim();
      return t;
    });
    return token;
  });
  return (text: out, phones: phones);
}

/// Puts the original numbers back (after parsing, on device).
String restorePhones(String text, Map<String, String> phones) {
  var out = text;
  for (final e in phones.entries) {
    out = out.replaceAll(e.key, e.value);
  }
  return out;
}

Preprocessed preprocess(String raw, {String? nameHintOverride}) {
  final stripped = stripWhatsApp(raw);
  final redacted = redactPhones(stripped.text);
  var text = redacted.text;
  final truncated = text.length > maxParseChars;
  if (truncated) text = text.substring(0, maxParseChars);
  final hint = nameHintOverride ?? stripped.sender;
  return (
    text: text,
    nameHint: hint == null ? null : redactPhones(hint).text,
    phones: redacted.phones,
    truncated: truncated,
  );
}
