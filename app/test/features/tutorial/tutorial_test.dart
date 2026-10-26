import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/features/tutorial/tutorial_screen.dart';

import '../../helpers/pump_widget.dart';

void main() {
  testWidgets('tour pages through to the end and opens real screens', (
    tester,
  ) async {
    await pumpRouted(
      tester,
      const TutorialScreen(),
      pushed: true,
      stubs: [Routes.capturePaste],
    );
    expect(find.text('Welcome to Pally'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Add orders in seconds'), findsOneWidget);
    await tester.tap(find.text('Show me'));
    await tester.pumpAndSettle();
    expect(find.text('stub:${Routes.capturePaste}'), findsOneWidget);
  });
}
