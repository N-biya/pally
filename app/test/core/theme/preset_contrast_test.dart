import 'package:flutter/services.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/theme/contrast.dart';
import 'package:parchi/core/theme/presets.dart';

/// DS-04: every built-in preset, light and dark, passes AA for every
/// text/background pair in [contrastPairs] (FE §2.1).
void main() {
  test('pair list covers the FE §2.1 pairs', () {
    final names = contrastPairs.map((p) => '${p.$1}/${p.$2}').toSet();
    expect(
      names,
      containsAll([
        'ink/paper',
        'ink/paperRaised',
        'inkMuted/paper',
        'onBrand/brand',
        'onStamp/stamp',
        'onHighlight/highlight',
        'danger/dangerSoft',
        'success/successSoft',
        'inkFaint/paperSunken',
      ]),
    );
  });

  for (final preset in ThemePreset.values) {
    for (final brightness in Brightness.values) {
      test('${preset.name} ${brightness.name} passes AA', () {
        final colors = preset.tokens(brightness).colors;
        final failures = <String>[];
        for (final (fg, bg, min) in contrastPairs) {
          final ratio = contrastRatio(colors[fg]!, colors[bg]!);
          if (ratio < min) {
            failures.add('$fg on $bg = ${ratio.toStringAsFixed(2)} (< $min)');
          }
        }
        expect(failures, isEmpty, reason: failures.join('\n'));
      });
    }
  }
}
