import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/router/routes.dart';

/// Where the app should start, decided on the splash screen (FE §5.1).
enum AppStart { loading, signedOut, needsOnboarding, ready }

/// Stub start state. AUTH-04 replaces this with the real session + business
/// check; until then the app opens straight into the shell.
class AppStartNotifier extends Notifier<AppStart> {
  @override
  AppStart build() => AppStart.ready;

  // ignore: use_setters_to_change_properties — mirrors the future auth API.
  void set(AppStart value) => state = value;
}

final appStartProvider = NotifierProvider<AppStartNotifier, AppStart>(
  AppStartNotifier.new,
);

/// Pure redirect rule: returns the path to go to, or null to stay.
String? resolveStartRedirect(AppStart start, String location) {
  bool under(String prefix) => location.startsWith(prefix);
  final onSplash = location == Routes.splash;
  final onAuth = under('/auth/');
  final onOnboarding = under('/onboarding/');

  return switch (start) {
    AppStart.loading => onSplash ? null : Routes.splash,
    AppStart.signedOut => onAuth ? null : Routes.signIn,
    AppStart.needsOnboarding => onOnboarding ? null : Routes.onboardingBusiness,
    AppStart.ready => onSplash || onAuth || onOnboarding ? Routes.today : null,
  };
}
