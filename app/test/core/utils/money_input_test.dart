import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/utils/money_input.dart';

void main() {
  test('parses common ways of typing an amount', () {
    expect(parseMoneyInput('3200'), 320000);
    expect(parseMoneyInput('3,200'), 320000);
    expect(parseMoneyInput('Rs 3,200'), 320000);
    expect(parseMoneyInput('rs. 3200'), 320000);
    expect(parseMoneyInput('PKR 3200.5'), 320050);
    expect(parseMoneyInput(' 0.05 '), 5);
    expect(parseMoneyInput('۳۲۰۰'), 320000, reason: 'Urdu digits');
    expect(parseMoneyInput('٣٢٠٠'), 320000, reason: 'Arabic-Indic digits');
  });

  test('rejects invalid amounts', () {
    for (final s in ['', 'abc', '-5', '3.205', '12.3.4', 'Rs']) {
      expect(parseMoneyInput(s), isNull, reason: s);
    }
  });

  test('round-trips to editable text', () {
    expect(moneyInputText(320000), '3200');
    expect(moneyInputText(320050), '3200.50');
    expect(parseMoneyInput(moneyInputText(123405)), 123405);
  });
}
