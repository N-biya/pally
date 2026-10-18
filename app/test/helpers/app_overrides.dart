import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_auth.dart';

/// Start state that never resolves itself (no Supabase in tests).
class FixedAppStart extends AppStartNotifier {
  FixedAppStart(this.initial);

  final AppStart initial;

  @override
  AppStart build() => initial;
}

/// Everything `ParchiApp` needs to build in a widget test.
Future<List<Override>> appOverrides({
  AppStart start = AppStart.ready,
  Map<String, Object> prefs = const {},
  MockAuthRepository? auth,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  return [
    sharedPreferencesProvider.overrideWithValue(
      await SharedPreferences.getInstance(),
    ),
    appStartProvider.overrideWith(() => FixedAppStart(start)),
    ...authOverrides(auth ?? fakeAuthRepository().repo),
  ];
}
