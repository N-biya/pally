import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/features/payments/domain/ocr/payment_ocr.dart';

import 'ocr_fixtures.dart';

/// Karachi local `YYYY-MM-DD HH:MM` for a UTC instant (UTC+5).
String karachi(DateTime utc) {
  final k = utc.add(const Duration(hours: 5));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${k.year}-${two(k.month)}-${two(k.day)} ${two(k.hour)}:${two(k.minute)}';
}

void main() {
  test('at least 15 fixtures', () {
    expect(ocrFixtures.length, greaterThanOrEqualTo(15));
  });

  for (final f in ocrFixtures) {
    test(f.name, () {
      final r = parsePaymentText(f.text);
      expect(r.provider, f.provider, reason: 'provider');
      expect(r.amountPaisa?.value, f.amountPaisa, reason: 'amount');
      expect(r.transactionRef?.value, f.ref, reason: 'transaction ID');
      expect(
        r.paidAt == null ? null : karachi(r.paidAt!.value),
        f.at,
        reason: 'date/time',
      );
      expect(r.method?.value, f.method, reason: 'method');
    });
  }

  test('confidence: labelled on a known receipt is high', () {
    final r = parsePaymentText(ocrFixtures.first.text);
    expect(r.amountPaisa!.confidence, OcrConfidence.high);
    expect(r.transactionRef!.confidence, OcrConfidence.high);
    expect(r.paidAt!.confidence, OcrConfidence.high);
    expect(r.amountPaisa!.source, contains('2,000'));
  });

  test('confidence: unknown app is never high', () {
    final r = parsePaymentText(
      ocrFixtures.firstWhere((f) => f.name.startsWith('generic, largest')).text,
    );
    expect(r.amountPaisa!.confidence, isNot(OcrConfidence.high));
    expect(r.transactionRef!.confidence, isNot(OcrConfidence.high));
  });

  test('no time means noon, medium confidence', () {
    final r = parsePaymentText('JazzCash\nRs 100\n17 Oct 2026');
    expect(r.paidAt!.confidence, OcrConfidence.medium);
  });

  test('empty text gives nothing', () {
    expect(parsePaymentText('').isEmpty, isTrue);
  });
}
