import 'package:integration_test/integration_test.dart';

import '../test/e2e/e2e_scenarios.dart';

/// QA-02 on a real phone or emulator:
/// `flutter test integration_test/e2e_test.dart -d <device>`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  defineE2eScenarios();
}
