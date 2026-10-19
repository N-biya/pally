import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// Phone numbers are stored as E.164 (`+923001234567`); Pakistan is the
/// default region, so local formats work as people type them:
/// `0300 1234567`, `300-1234567`, `+92 300 1234567`, `0092300…`.
abstract final class Phone {
  /// E.164 for a valid number, else null.
  static String? normalize(String input) {
    final cleaned = input.trim();
    if (cleaned.isEmpty) return null;
    try {
      final parsed = PhoneNumber.parse(
        cleaned.startsWith('00') ? '+${cleaned.substring(2)}' : cleaned,
        callerCountry: IsoCode.PK,
      );
      return parsed.isValid() ? parsed.international : null;
    } on Object {
      return null;
    }
  }

  /// Valid Pakistani mobile (WhatsApp numbers are mobiles).
  static bool isPakMobile(String e164) {
    try {
      final p = PhoneNumber.parse(e164);
      return p.isoCode == IsoCode.PK && p.isValid(type: PhoneNumberType.mobile);
    } on Object {
      return false;
    }
  }

  /// For showing to people: Pakistani numbers in the familiar local form
  /// (`0300 1234567`, `042 35761234`), others as `+971 50 123 4567`.
  /// Unparseable input is returned unchanged.
  static String display(String e164) {
    try {
      final p = PhoneNumber.parse(e164);
      return p.isoCode == IsoCode.PK
          ? '0${p.formatNsn()}'
          : '+${p.countryCode} ${p.formatNsn()}';
    } on Object {
      return e164;
    }
  }

  /// `+923001234567` → `300 1234567` for display after a fixed `+92`.
  static String localDigits(String e164) {
    if (!e164.startsWith('+92')) return e164;
    final nsn = e164.substring(3);
    return nsn.length > 3 ? '${nsn.substring(0, 3)} ${nsn.substring(3)}' : nsn;
  }
}
