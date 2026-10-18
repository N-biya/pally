import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/features/auth/application/auth_state.dart';
import 'package:parchi/features/auth/data/auth_repository.dart';
import 'package:parchi/features/onboarding/application/onboarding.dart';

/// Where the app should start (FE §5.1).
enum AppStart { loading, signedOut, needsOnboarding, ready }

/// Derives [AppStart] from the auth session and the user's business, and
/// re-derives on every auth event (sign in/out, email link, refresh).
class AppStartNotifier extends Notifier<AppStart> {
  @override
  AppStart build() {
    ref.listen(authStateChangesProvider, (_, _) => unawaited(_resolve()));
    unawaited(Future.microtask(_resolve));
    return AppStart.loading;
  }

  Future<void> _resolve() async {
    final session = ref.read(authRepositoryProvider).currentSession;
    if (session == null) {
      ref.read(currentBusinessIdProvider.notifier).set(null);
      state = AppStart.signedOut;
      return;
    }
    try {
      final business = await ref.read(businessRepositoryProvider).resolve();
      ref.read(currentBusinessIdProvider.notifier).set(business?.id);
      // Mid-onboarding the business already exists; stay until the last step.
      final onboarding = ref.read(onboardingInProgressProvider);
      state = business == null || onboarding
          ? AppStart.needsOnboarding
          : AppStart.ready;
    } on Object {
      // Offline with nothing cached: onboarding explains it needs internet.
      state = AppStart.needsOnboarding;
    }
  }

  /// For tests and for flows that already know the answer (onboarding).
  // ignore: use_setters_to_change_properties — mirrors notifier APIs.
  void set(AppStart value) => state = value;
}

final appStartProvider = NotifierProvider<AppStartNotifier, AppStart>(
  AppStartNotifier.new,
);

/// Pure redirect rule. Returns where to go, or null to stay.
///
/// Protected destinations are remembered in `?from=` through splash and
/// sign-in (e.g. a WhatsApp share that arrived while signed out) and
/// restored once the user is ready. A password-recovery session may stay
/// on the reset screen.
String? resolveStartRedirect(
  AppStart start,
  Uri uri, {
  bool recovering = false,
}) {
  final path = uri.path;
  bool under(String prefix) => path.startsWith(prefix);
  final onSplash = path == Routes.splash;
  final onAuth = under('/auth/');
  final onOnboarding = under('/onboarding/');
  final from =
      uri.queryParameters['from'] ??
      (onSplash || onAuth || onOnboarding ? null : uri.toString());

  String withFrom(String target) => from == null
      ? target
      : Uri(path: target, queryParameters: {'from': from}).toString();

  return switch (start) {
    AppStart.loading => onSplash ? null : withFrom(Routes.splash),
    AppStart.signedOut => onAuth ? null : withFrom(Routes.signIn),
    AppStart.needsOnboarding =>
      onOnboarding ? null : withFrom(Routes.onboardingBusiness),
    AppStart.ready when recovering && path == Routes.resetPassword => null,
    AppStart.ready =>
      onSplash || onAuth || onOnboarding ? (from ?? Routes.today) : null,
  };
}
