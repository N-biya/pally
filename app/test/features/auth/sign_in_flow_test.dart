import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:parchi/app.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/business_mappers.dart';
import 'package:parchi/core/router/app_router.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:parchi/features/auth/domain/auth_failure.dart';
import 'package:parchi/features/auth/presentation/sign_in_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/fake_auth.dart';
import '../../helpers/sample_models.dart';

class _MockBusinessRepo extends Mock implements BusinessRepository {}

class _FakeSession extends Fake implements Session {}

void main() {
  group('sign-in screen', () {
    late MockAuthRepository auth;

    Future<GoRouterHolder> pumpSignedOut(WidgetTester tester) async {
      // A real phone size, so the whole form is laid out.
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final fake = fakeAuthRepository();
      auth = fake.repo;
      final container = ProviderContainer(
        overrides: await appOverrides(start: AppStart.signedOut, auth: auth),
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ParchiApp(),
        ),
      );
      await tester.pumpAndSettle();
      return GoRouterHolder(container);
    }

    testWidgets('signed-out users land on sign-in with all options', (
      tester,
    ) async {
      final app = await pumpSignedOut(tester);
      expect(app.location, Routes.signIn);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      await tester.ensureVisible(find.text('Forgot password?'));
      expect(find.text('Create account'), findsOneWidget);
      expect(find.text('Forgot password?'), findsOneWidget);
    });

    testWidgets('language toggle switches to Urdu before signing in', (
      tester,
    ) async {
      await pumpSignedOut(tester);
      await tester.tap(find.text('اردو'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('سائن ان').last);
      expect(find.text('سائن ان'), findsWidgets);
      expect(
        Directionality.of(tester.element(find.byType(SignInScreen))),
        TextDirection.rtl,
      );
    });

    testWidgets('wrong password shows inline; unconfirmed email → verify', (
      tester,
    ) async {
      final app = await pumpSignedOut(tester);
      when(() => auth.signInWithEmail(any(), any())).thenThrow(
        const AuthFailureException(AuthFailure.invalidCredentials),
      );
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'sana@example.com');
      await tester.enterText(fields.at(1), 'Kh@rif-mango-9');
      await tapVisible(tester, find.text('Sign in').last);
      expect(find.text('Email or password is wrong.'), findsOneWidget);

      when(() => auth.signInWithEmail(any(), any())).thenThrow(
        const AuthFailureException(AuthFailure.emailNotConfirmed),
      );
      await tapVisible(tester, find.text('Sign in').last);
      expect(app.location, startsWith(Routes.verifyEmail));
    });

    testWidgets('cancelling Google shows nothing', (tester) async {
      await pumpSignedOut(tester);
      when(() => auth.signInWithGoogle()).thenThrow(
        const AuthFailureException(AuthFailure.cancelled),
      );
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    });
  });

  group('AppStartNotifier', () {
    late AppDatabase db;
    late MockAuthRepository auth;
    late StreamController<AuthState> events;
    setUp(() {
      db = inMemoryDatabase();
      final fake = fakeAuthRepository();
      auth = fake.repo;
      events = fake.events;
    });
    tearDown(() async {
      await events.close();
      await db.close();
    });

    /// Real AppStartNotifier (no FixedAppStart override).
    ProviderContainer container({BusinessRepository? businesses}) {
      final c = ProviderContainer(
        overrides: [
          ...authOverrides(auth),
          businessRepositoryProvider.overrideWithValue(
            businesses ?? BusinessRepository(db),
          ),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    /// Listen like the router does: Riverpod 3 pauses providers that are
    /// only read, and a paused provider misses auth events.
    Future<AppStart> settle(ProviderContainer c) async {
      c.listen(appStartProvider, (_, _) {});
      await pumpEventQueue();
      return c.read(appStartProvider);
    }

    Future<void> addBusiness() => db
        .into(db.businesses)
        .insert(fullBusiness().copyWith(deletedAt: null).toRow());

    test('no session → signedOut', () async {
      expect(await settle(container()), AppStart.signedOut);
    });

    test('session without a business → needsOnboarding', () async {
      when(() => auth.currentSession).thenReturn(_FakeSession());
      final c = container();
      expect(await settle(c), AppStart.needsOnboarding);
      expect(c.read(currentBusinessIdProvider), isNull);
    });

    test('session with a local business → ready, business id set', () async {
      await addBusiness();
      when(() => auth.currentSession).thenReturn(_FakeSession());
      final c = container();
      expect(await settle(c), AppStart.ready);
      expect(c.read(currentBusinessIdProvider), bizId);
    });

    test('lookup failure (offline) falls back to onboarding', () async {
      final repo = _MockBusinessRepo();
      when(repo.resolve).thenThrow(Exception('offline'));
      when(() => auth.currentSession).thenReturn(_FakeSession());
      expect(
        await settle(container(businesses: repo)),
        AppStart.needsOnboarding,
      );
    });

    test('re-resolves on every auth event', () async {
      final c = container();
      expect(await settle(c), AppStart.signedOut);

      await addBusiness();
      when(() => auth.currentSession).thenReturn(_FakeSession());
      events.add(const AuthState(AuthChangeEvent.signedIn, null));
      await pumpEventQueue();
      expect(c.read(appStartProvider), AppStart.ready);

      when(() => auth.currentSession).thenReturn(null);
      events.add(const AuthState(AuthChangeEvent.signedOut, null));
      await pumpEventQueue();
      expect(c.read(appStartProvider), AppStart.signedOut);
      expect(c.read(currentBusinessIdProvider), isNull);
    });
  });

  test('BusinessRepository.resolve caches the server copy locally', () async {
    final db = inMemoryDatabase();
    addTearDown(db.close);
    final wire = fullBusiness().copyWith(deletedAt: null).toWire()
      ..['ai_daily_quota'] = 40;
    final repo = BusinessRepository(db, fetchRemote: () async => wire);
    final b = await repo.resolve();
    expect(b?.id, bizId);
    expect((await BusinessRepository(db).local())?.name, 'Sweet Tooth Bakes');
  });
}

Future<void> tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Reads the router's current location from a container.
class GoRouterHolder {
  GoRouterHolder(this.container);
  final ProviderContainer container;
  String get location => container.read(routerProvider).state.uri.toString();
}
