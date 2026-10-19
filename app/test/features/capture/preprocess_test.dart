import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/features/capture/domain/preprocess.dart';

void main() {
  group('WhatsApp copy formats', () {
    final samples = <String, ({String text, String? sender})>{
      '[17/10, 4:12 pm] Ayesha Khan: 2 pound cake kal': (
        text: '2 pound cake kal',
        sender: 'Ayesha Khan',
      ),
      '[17/10/2026, 4:12:33 PM] Ayesha Khan: cake': (
        text: 'cake',
        sender: 'Ayesha Khan',
      ),
      '17/10/2026, 4:12 pm - Bilal: 2 kg biryani': (
        text: '2 kg biryani',
        sender: 'Bilal',
      ),
      '17/10/26, 16:12 - Sana Baji: kheer': (
        text: 'kheer',
        sender: 'Sana Baji',
      ),
      '‎[17/10, 9:05 am] Ammi: ok': (text: 'ok', sender: 'Ammi'),
      '17.10.2026, 4:12 p.m. - Hina: frock': (text: 'frock', sender: 'Hina'),
      '[18/10, 10:00 am] Ayesha: kal 4 baje\n'
          '[18/10, 10:01 am] Ayesha: DHA phase 5': (
        text: 'kal 4 baje\nDHA phase 5',
        sender: 'Ayesha',
      ),
      // A message spanning lines: continuation lines are kept.
      '[18/10, 10:00 am] Zara: 1 cake\n2 lb\nHappy Birthday': (
        text: '1 cake\n2 lb\nHappy Birthday',
        sender: 'Zara',
      ),
      // Seller and customer both: the most frequent sender wins.
      '[18/10, 10:00 am] Nida: 6 cupcakes\n'
          '[18/10, 10:02 am] Sweet Tooth: ji\n'
          '[18/10, 10:03 am] Nida: Saturday': (
        text: '6 cupcakes\nji\nSaturday',
        sender: 'Nida',
      ),
      // Unsaved contact shows as a number: not a name hint.
      '[18/10, 10:00 am] +92 300 1234567: 1 cake': (
        text: '1 cake',
        sender: null,
      ),
      'just plain text, no format': (
        text: 'just plain text, no format',
        sender: null,
      ),
      // Colons inside the message stay.
      '[18/10, 10:00 am] Rabia: time: 4:30 pm': (
        text: 'time: 4:30 pm',
        sender: 'Rabia',
      ),
    };
    for (final MapEntry(key: raw, value: want) in samples.entries) {
      test(raw.split('\n').first, () {
        final got = stripWhatsApp(raw);
        expect(got.text, want.text);
        expect(got.sender, want.sender);
      });
    }
  });

  group('phone redaction', () {
    final redacts = <String>[
      '0300 1234567',
      '0300-1234567',
      '03001234567',
      '+92 300 1234567',
      '+923001234567',
      '92 300 1234567',
      '(042) 35761234',
      '042-35761234',
      '3001234567',
      '+971 50 123 4567',
    ];
    for (final n in redacts) {
      test('redacts "$n"', () {
        final r = redactPhones('call me on $n please');
        expect(r.text, 'call me on [[PHONE_1]] please');
        expect(r.phones['[[PHONE_1]]'], n);
      });
    }

    final keeps = <String>[
      'Rs 3,200',
      '2 pound cake',
      '17/10/2026',
      'House 12, Street 4',
      'order #1024',
      'time 4:30 pm',
      'Rs 12500',
      'CNIC 35202',
    ];
    for (final t in keeps) {
      test('keeps "$t"', () => expect(redactPhones(t).text, t));
    }

    test('same number, any format → one token; others numbered', () {
      final r = redactPhones(
        'mera 0300 1234567 hai, +923001234567 pe whatsapp, '
        'bhai ka 0321-7654321',
      );
      expect(
        r.text,
        'mera [[PHONE_1]] hai, [[PHONE_1]] pe whatsapp, bhai ka [[PHONE_2]]',
      );
      expect(r.phones.length, 2);
    });

    test('restore puts originals back', () {
      final r = redactPhones('call 0300 1234567');
      expect(restorePhones(r.text, r.phones), 'call 0300 1234567');
      expect(restorePhones('[[PHONE_1]]', r.phones), '0300 1234567');
    });
  });

  group('preprocess', () {
    test('strips format, redacts, keeps the name hint', () {
      final p = preprocess(
        '[18/10, 10:00 am] Ayesha Khan: 1 cake, number 0300 1234567',
      );
      expect(p.text, '1 cake, number [[PHONE_1]]');
      expect(p.nameHint, 'Ayesha Khan');
      expect(p.phones, {'[[PHONE_1]]': '0300 1234567'});
      expect(p.truncated, isFalse);
    });

    test('caps at 4,000 characters and says so', () {
      final p = preprocess('a' * 4500);
      expect(p.text.length, maxParseChars);
      expect(p.truncated, isTrue);
    });

    test('deterministic: same raw → same tokens', () {
      const raw = 'a 0300 1234567 b 0321 7654321';
      expect(preprocess(raw).text, preprocess(raw).text);
      expect(preprocess(raw).phones, preprocess(raw).phones);
    });
  });
}
