import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/router/start_redirect.dart';

void main() {
  final cases = <(AppStart, String, String?)>[
    (AppStart.loading, Routes.splash, null),
    (AppStart.loading, Routes.today, Routes.splash),
    (AppStart.signedOut, Routes.splash, Routes.signIn),
    (AppStart.signedOut, Routes.today, Routes.signIn),
    (AppStart.signedOut, Routes.signUp, null),
    (AppStart.signedOut, Routes.resetPassword, null),
    (AppStart.needsOnboarding, Routes.splash, Routes.onboardingBusiness),
    (AppStart.needsOnboarding, Routes.signIn, Routes.onboardingBusiness),
    (AppStart.needsOnboarding, Routes.onboardingLook, null),
    (AppStart.ready, Routes.splash, Routes.today),
    (AppStart.ready, Routes.signIn, Routes.today),
    (AppStart.ready, Routes.onboardingBusiness, Routes.today),
    (AppStart.ready, Routes.order('42'), null),
    (AppStart.ready, Routes.settingsSync, null),
  ];

  for (final (start, from, expected) in cases) {
    test('${start.name} at $from → ${expected ?? 'stay'}', () {
      expect(resolveStartRedirect(start, from), expected);
    });
  }

  test('path helpers build FE §4 paths', () {
    expect(Routes.editOrder('a1'), '/orders/a1/edit');
    expect(Routes.captureReview('d9'), '/capture/review/d9');
    expect(Routes.newPayment(orderId: 'o1'), '/payments/new?orderId=o1');
    expect(
      Routes.newPayment(orderId: 'o1', draftImage: 'x'),
      '/payments/new?orderId=o1&draftImage=x',
    );
  });
}
