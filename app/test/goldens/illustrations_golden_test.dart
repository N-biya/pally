@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/widgets/app_illustration.dart';

import '../helpers/pump_widget.dart';

/// Contact sheet of every illustration, for reviewing placeholder art.
void main() {
  testWidgets('all illustrations', (tester) async {
    tester.view.physicalSize = const Size(560, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      RepaintBoundary(
        key: const ValueKey('sheet'),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final i in Illustration.values) AppIllustration(i, size: 100),
          ],
        ),
      ),
    );
    await expectLater(
      find.byKey(const ValueKey('sheet')),
      matchesGoldenFile('goldens/illustrations.png'),
    );
  });
}
