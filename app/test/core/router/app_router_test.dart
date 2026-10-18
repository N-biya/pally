import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/app.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/router/app_router.dart';
import 'package:parchi/core/router/placeholder_screen.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_auth.dart';

void main() {
  late ProviderContainer container;

  Future<GoRouter> pumpApp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    container = ProviderContainer(
      overrides: [
        ...authOverrides(fakeAuthRepository().repo),
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ParchiApp(),
      ),
    );
    await tester.pumpAndSettle();
    return container.read(routerProvider);
  }

  // `state` includes pushed routes; currentConfiguration.uri does not.
  String location(GoRouter router) => router.state.uri.toString();

  testWidgets('splash redirects to Today and shows the tab shell', (
    tester,
  ) async {
    final router = await pumpApp(tester);
    expect(location(router), Routes.today);
    for (final label in ['Today', 'Orders', 'Customers', 'More']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('tapping a tab switches branch', (tester) async {
    final router = await pumpApp(tester);
    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    expect(location(router), Routes.orders);
  });

  testWidgets('New button opens the capture sheet', (tester) async {
    final router = await pumpApp(tester);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Paste message'), findsOneWidget);
    await tester.tap(find.text('Write it myself'));
    await tester.pumpAndSettle();
    expect(location(router), Routes.newOrder);
  });

  testWidgets('changing start state re-runs the redirect', (tester) async {
    final router = await pumpApp(tester);
    container.read(appStartProvider.notifier).set(AppStart.signedOut);
    await tester.pumpAndSettle();
    expect(location(router), Routes.signIn);
  });

  testWidgets('every FE §4 route resolves to a screen', (tester) async {
    final router = await pumpApp(tester);
    final paths = [
      Routes.prepList('2026-10-17'),
      Routes.deliveryList('2026-10-17'),
      Routes.orders,
      Routes.ordersCalendar,
      Routes.order('o1'),
      Routes.editOrder('o1'),
      Routes.newOrder,
      Routes.capturePaste,
      Routes.captureReview('d1'),
      Routes.captureQueue,
      Routes.newPayment(orderId: 'o1'),
      Routes.payment('p1'),
      Routes.customers,
      Routes.customer('c1'),
      Routes.editCustomer('c1'),
      Routes.more,
      Routes.catalog,
      Routes.product('pr1'),
      Routes.insights,
      Routes.templates,
      Routes.template('t1'),
      Routes.settings,
      Routes.settingsAppearance,
      Routes.settingsLanguage,
      Routes.settingsReminders,
      Routes.settingsWhatsapp,
      Routes.settingsPrivacy,
      Routes.settingsSecurity,
      Routes.settingsSync,
      Routes.settingsExport,
      Routes.settingsAccount,
    ];
    for (final path in paths) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(location(router), path, reason: path);
      expect(find.byType(PlaceholderScreen), findsWidgets, reason: path);
    }

    container.read(appStartProvider.notifier).set(AppStart.signedOut);
    for (final path in [
      Routes.signIn,
      Routes.signUp,
      Routes.verifyEmail,
      Routes.resetPassword,
    ]) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(location(router), path, reason: path);
    }

    container.read(appStartProvider.notifier).set(AppStart.needsOnboarding);
    for (final path in [
      Routes.onboardingBusiness,
      Routes.onboardingProducts,
      Routes.onboardingLook,
      Routes.onboardingAiPrivacy,
    ]) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(location(router), path, reason: path);
    }
  });
}
