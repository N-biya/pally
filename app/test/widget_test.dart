import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/main.dart';

void main() {
  testWidgets('placeholder shell renders the wordmark and tagline', (
    tester,
  ) async {
    await tester.pumpWidget(const ParchiApp());

    expect(find.text('Parchi'), findsOneWidget);
    expect(find.text('WhatsApp orders, sorted.'), findsOneWidget);
  });
}
