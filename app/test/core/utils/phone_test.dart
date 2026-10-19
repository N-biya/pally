import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/utils/phone.dart';

void main() {
  group('Phone.normalize (CUS-01)', () {
    const mobile = '+923001234567';
    final cases = <String, String?>{
      // Mobile, the ways people type it.
      '03001234567': mobile,
      '0300-1234567': mobile,
      '0300 1234567': mobile,
      '0300 123 4567': mobile,
      '(0300) 1234567': mobile,
      '3001234567': mobile,
      '923001234567': mobile,
      '+923001234567': mobile,
      '+92 300 1234567': mobile,
      '+92-300-1234567': mobile,
      '0092 300 1234567': mobile,
      '00923001234567': mobile,
      ' 0300 1234567 ': mobile,
      '0321-7654321': '+923217654321',
      '0345 9876543': '+923459876543',
      // Landlines.
      '042-35761234': '+924235761234',
      '04235761234': '+924235761234',
      '+92 21 34567890': '+922134567890',
      '051-2345678': '+92512345678',
      // Foreign numbers keep their country.
      '+971 50 123 4567': '+971501234567',
      '+44 7911 123456': '+447911123456',
      // Invalid.
      '': null,
      '   ': null,
      '123': null,
      'abc': null,
      '0300': null,
      '+92 300': null,
      '0213456789': null,
    };
    for (final MapEntry(key: input, value: expected) in cases.entries) {
      test("'$input' → $expected", () {
        expect(Phone.normalize(input), expected);
      });
    }
  });

  group('Phone.display', () {
    test('Pakistani numbers in local form', () {
      expect(Phone.display('+923001234567'), '0300 1234567');
      expect(Phone.display('+924235761234'), '042 35761234');
    });
    test('foreign numbers keep the country code', () {
      expect(Phone.display('+971501234567'), startsWith('+971 '));
    });
    test('junk is returned unchanged', () {
      expect(Phone.display('not a phone'), 'not a phone');
    });
  });

  test('isPakMobile', () {
    expect(Phone.isPakMobile('+923001234567'), isTrue);
    expect(Phone.isPakMobile('+924235761234'), isFalse);
    expect(Phone.isPakMobile('+971501234567'), isFalse);
  });

  test('localDigits for display after +92', () {
    expect(Phone.localDigits('+923001234567'), '300 1234567');
    expect(Phone.localDigits('+971501234567'), '+971501234567');
  });
}
