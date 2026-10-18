import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/utils/phone.dart';

void main() {
  group('Phone.normalize', () {
    test('Pakistani formats people actually type', () {
      for (final input in [
        '03001234567',
        '0300 1234567',
        '0300-1234567',
        '3001234567',
        '+92 300 1234567',
        '+923001234567',
        '00923001234567',
        ' 0300 123 4567 ',
      ]) {
        expect(Phone.normalize(input), '+923001234567', reason: input);
      }
    });

    test('foreign numbers keep their country', () {
      expect(Phone.normalize('+971 50 123 4567'), '+971501234567');
      expect(Phone.normalize('+44 7911 123456'), '+447911123456');
    });

    test('invalid or empty → null', () {
      for (final input in ['', '   ', '123', 'abc', '0300', '+92 300']) {
        expect(Phone.normalize(input), isNull, reason: input);
      }
    });
  });

  test('isPakMobile', () {
    expect(Phone.isPakMobile('+923001234567'), isTrue);
    expect(Phone.isPakMobile('+924235761234'), isFalse); // Lahore landline
    expect(Phone.isPakMobile('+971501234567'), isFalse);
  });

  test('localDigits for display after +92', () {
    expect(Phone.localDigits('+923001234567'), '300 1234567');
    expect(Phone.localDigits('+971501234567'), '+971501234567');
  });
}
