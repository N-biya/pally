import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/router/start_redirect.dart';

void main() {
  String? go(AppStart s, String location, {bool recovering = false}) =>
      resolveStartRedirect(s, Uri.parse(location), recovering: recovering);

  group('basic routing', () {
    final cases = <(AppStart, String, String?)>[
      (AppStart.loading, Routes.splash, null),
      (AppStart.signedOut, Routes.signUp, null),
      (AppStart.signedOut, Routes.resetPassword, null),
      (AppStart.signedOut, Routes.splash, Routes.signIn),
      (AppStart.needsOnboarding, Routes.onboardingLook, null),
      (AppStart.needsOnboarding, Routes.splash, Routes.onboardingBusiness),
      (AppStart.needsOnboarding, Routes.signIn, Routes.onboardingBusiness),
      (AppStart.ready, Routes.splash, Routes.today),
      (AppStart.ready, Routes.signIn, Routes.today),
      (AppStart.ready, Routes.authCallback, Routes.today),
      (AppStart.ready, Routes.onboardingBusiness, Routes.today),
      (AppStart.ready, '/orders/42', null),
      (AppStart.ready, Routes.settingsSync, null),
    ];
    for (final (start, from, expected) in cases) {
      test('${start.name} at $from → ${expected ?? 'stay'}', () {
        expect(go(start, from), expected);
      });
    }
  });

  group('remembers where the user was going', () {
    test('signed out at a protected screen → sign-in?from=…', () {
      expect(
        go(AppStart.signedOut, '/capture/review/d1'),
        '/auth/sign-in?from=%2Fcapture%2Freview%2Fd1',
      );
    });

    test('loading keeps the destination on the splash', () {
      expect(go(AppStart.loading, '/orders/7'), '/splash?from=%2Forders%2F7');
    });

    test('the destination survives splash → sign-in → onboarding', () {
      expect(
        go(AppStart.signedOut, '/splash?from=%2Fcapture%2Fpaste'),
        '/auth/sign-in?from=%2Fcapture%2Fpaste',
      );
      expect(
        go(AppStart.needsOnboarding, '/auth/sign-in?from=%2Fcapture%2Fpaste'),
        '/onboarding/business?from=%2Fcapture%2Fpaste',
      );
    });

    test('ready restores it instead of Today', () {
      expect(
        go(AppStart.ready, '/onboarding/ai-privacy?from=%2Fcapture%2Fpaste'),
        '/capture/paste',
      );
      expect(
        go(AppStart.ready, '/auth/sign-in?from=%2Forders%2F7'),
        '/orders/7',
      );
    });

    test('query strings of the destination are kept', () {
      expect(
        go(AppStart.signedOut, '/payments/new?orderId=o1'),
        '/auth/sign-in?from=%2Fpayments%2Fnew%3ForderId%3Do1',
      );
    });
  });

  group('password recovery', () {
    test('a recovery session may stay on the reset screen', () {
      expect(
        go(AppStart.ready, Routes.resetPassword, recovering: true),
        isNull,
      );
    });

    test('without recovery, a signed-in user leaves it', () {
      expect(go(AppStart.ready, Routes.resetPassword), Routes.today);
    });
  });

  test('path helpers build FE §4 paths', () {
    expect(Routes.editOrder('a1'), '/orders/a1/edit');
    expect(Routes.captureReview('d9'), '/capture/review/d9');
    expect(Routes.newPayment(orderId: 'o1'), '/payments/new?orderId=o1');
    expect(
      Routes.verifyEmailFor('a@b.co'),
      '/auth/verify-email?email=a%40b.co',
    );
  });
}
