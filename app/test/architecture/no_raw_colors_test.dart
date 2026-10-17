import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// CI guard (DS-01): raw colours are allowed only inside `lib/core/theme/`.
/// Everything else reads theme tokens.
void main() {
  test('no Colors.* or hex colour literals outside core/theme', () {
    final banned = RegExp(
      r'\bColors\.|\bColor\(\s*0x|Color\.from(ARGB|RGBO)\(|#[0-9A-Fa-f]{6}\b',
    );
    final offenders = <String>[];

    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.endsWith('.g.dart'))
        .where((f) => !f.path.endsWith('.freezed.dart'))
        .where(
          (f) => !f.path.replaceAll(r'\', '/').startsWith('lib/core/theme/'),
        );

    for (final file in files) {
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (banned.hasMatch(lines[i])) {
          offenders.add('${file.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }

    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
