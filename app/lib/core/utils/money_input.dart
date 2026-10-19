/// Parses what sellers type into a money field: `3200`, `3,200`,
/// `Rs 3,200`, `3200.5` → integer paisa. Null when it isn't a valid
/// non-negative amount with at most 2 decimals. Western and Urdu/Arabic-
/// Indic digits are accepted.
int? parseMoneyInput(String input) {
  var s = input.trim();
  if (s.isEmpty) return null;
  s = _westernDigits(s)
      .replaceAll(RegExp(r'^(rs\.?|pkr|روپے)\s*', caseSensitive: false), '')
      .replaceAll(',', '')
      .replaceAll(' ', '');
  final m = RegExp(r'^(\d{1,8})(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) return null;
  return int.parse(m[1]!) * 100 + int.parse((m[2] ?? '0').padRight(2, '0'));
}

/// Paisa → editable text (`320000` → `3200`, `320050` → `3200.50`).
String moneyInputText(int paisa) => paisa % 100 == 0
    ? '${paisa ~/ 100}'
    : '${paisa ~/ 100}.${(paisa % 100).toString().padLeft(2, '0')}';

String _westernDigits(String s) {
  const eastern = '۰۱۲۳۴۵۶۷۸۹';
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final e = eastern.indexOf(ch);
    final a = arabic.indexOf(ch);
    b.write(e >= 0 ? '$e' : (a >= 0 ? '$a' : ch));
  }
  return b.toString();
}
