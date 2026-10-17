import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// CI guard (DS-05, FE §6): layouts must flip for Urdu, so `lib/` uses
/// directional padding/alignment instead of left/right variants.
void main() {
  test('no left/right-only EdgeInsets or Alignment in lib/', () {
    final banned = <RegExp, String>{
      RegExp(r'EdgeInsets\.only\([^)]*\b(left|right)\s*:'):
          'use EdgeInsetsDirectional.only(start:/end:)',
      RegExp(r'EdgeInsets\.fromLTRB\('): 'use EdgeInsetsDirectional.fromSTEB',
      RegExp(
        r'\bAlignment\.(centerLeft|centerRight|topLeft|topRight|'
        r'bottomLeft|bottomRight)\b',
      ): 'use AlignmentDirectional',
    };
    final offenders = <String>[];

    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.replaceAll(r'\', '/').contains('/generated/'));

    for (final file in files) {
      final source = file.readAsStringSync();
      for (final MapEntry(key: pattern, value: fix) in banned.entries) {
        for (final m in pattern.allMatches(source)) {
          final line = '\n'.allMatches(source.substring(0, m.start)).length + 1;
          offenders.add('${file.path}:$line: ${m[0]} → $fix');
        }
      }
    }

    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
