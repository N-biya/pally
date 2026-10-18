import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/business_mappers.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:parchi/features/onboarding/application/onboarding.dart';
import 'package:parchi/features/onboarding/presentation/business_details_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/fake_auth.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

class _FakeSession extends Fake implements Session {}

void main() {
  late AppDatabase db;
  late List<Map<String, Object?>> calls;
  setUp(() {
    db = inMemoryDatabase();
    calls = [];
  });
  tearDown(() => db.close());

  Map<String, Object?> serverRow(Map<String, Object?> p) =>
      (fullBusiness()
          .copyWith(
            id: p['p_id']! as String,
            name: p['p_name']! as String,
            type: BusinessType.values.firstWhere(
              (t) => t.dbValue == p['p_type'],
            ),
            ownerName: p['p_owner_name'] as String?,
            whatsappPhone: p['p_whatsapp_phone'] as String?,
            deletedAt: null,
          )
          .toWire()
        ..['ai_daily_quota'] = 60);

  ProviderContainer container(CreateBusinessRpc rpc) {
    final c = ProviderContainer(
      overrides: [
        businessRepositoryProvider.overrideWithValue(BusinessRepository(db)),
        onboardingServiceProvider.overrideWith(
          (ref) => OnboardingService(ref, rpc: rpc),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  group('OnboardingService.createBusiness', () {
    test(
      'sends trimmed values, caches the business, makes it current',
      () async {
        final c = container((p) async {
          calls.add(p);
          return serverRow(p);
        });
        final b = await c
            .read(onboardingServiceProvider)
            .createBusiness(
              name: '  Sana Bakes ',
              type: BusinessType.bakery,
              ownerName: 'Sana',
              whatsappPhone: '+923001234567',
            );

        final p = calls.single;
        expect(p['p_name'], 'Sana Bakes');
        expect(p['p_type'], 'bakery');
        expect(p['p_whatsapp_phone'], '+923001234567');
        expect(p['p_id'], matches(RegExp(r'^[0-9a-f-]{36}$')));
        expect(c.read(currentBusinessIdProvider), b.id);
        expect(c.read(onboardingInProgressProvider), isTrue);
        expect((await BusinessRepository(db).local())?.name, 'Sana Bakes');
      },
    );

    test(
      'already onboarded elsewhere → continues with that business',
      () async {
        final c = container(
          (_) => throw const PostgrestException(message: 'x', code: '23505'),
        );
        await db
            .into(db.businesses)
            .insert(fullBusiness().copyWith(deletedAt: null).toRow());
        final b = await c
            .read(onboardingServiceProvider)
            .createBusiness(
              name: 'Again',
              type: BusinessType.other,
            );
        expect(b.id, bizId);
        expect(c.read(currentBusinessIdProvider), bizId);
      },
    );

    test('offline → OnboardingFailure.offline, nothing saved', () async {
      final c = container((_) => throw const SocketException('down'));
      await expectLater(
        c
            .read(onboardingServiceProvider)
            .createBusiness(
              name: 'X',
              type: BusinessType.other,
            ),
        throwsA(
          isA<OnboardingException>().having(
            (e) => e.failure,
            'failure',
            OnboardingFailure.offline,
          ),
        ),
      );
      expect(await BusinessRepository(db).local(), isNull);
    });

    test(
      'a token refresh mid-onboarding keeps the user in onboarding',
      () async {
        final fake = fakeAuthRepository();
        when(() => fake.repo.currentSession).thenReturn(_FakeSession());
        final c = ProviderContainer(
          overrides: [
            ...authOverrides(fake.repo),
            businessRepositoryProvider.overrideWithValue(
              BusinessRepository(db),
            ),
            onboardingServiceProvider.overrideWith(
              (ref) => OnboardingService(ref, rpc: (p) async => serverRow(p)),
            ),
          ],
        );
        addTearDown(c.dispose);
        c.listen(appStartProvider, (_, _) {});
        await pumpEventQueue();
        expect(c.read(appStartProvider), AppStart.needsOnboarding);

        await c
            .read(onboardingServiceProvider)
            .createBusiness(
              name: 'Sana Bakes',
              type: BusinessType.bakery,
            );
        fake.events.add(const AuthState(AuthChangeEvent.tokenRefreshed, null));
        await pumpEventQueue();
        expect(c.read(appStartProvider), AppStart.needsOnboarding);

        c.read(onboardingServiceProvider).finish();
        expect(c.read(appStartProvider), AppStart.ready);
        expect(c.read(onboardingInProgressProvider), isFalse);
      },
    );
  });

  group('BusinessDetailsScreen', () {
    Future<GoRouter> pump(WidgetTester tester, CreateBusinessRpc rpc) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      return pumpRouted(
        tester,
        const BusinessDetailsScreen(),
        stubs: [Routes.onboardingProducts],
        overrides: [
          ...await appOverrides(start: AppStart.needsOnboarding),
          businessRepositoryProvider.overrideWithValue(BusinessRepository(db)),
          onboardingServiceProvider.overrideWith(
            (ref) => OnboardingService(ref, rpc: rpc),
          ),
        ],
      );
    }

    Finder input(String label) => find.descendant(
      of: find
          .ancestor(of: find.text(label), matching: find.byType(Column))
          .first,
      matching: find.byType(TextField),
    );

    Future<void> tapNext(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Next'));
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }

    testWidgets('requires a name and a type', (tester) async {
      await pump(tester, (p) async => serverRow(p));
      await tapNext(tester);
      expect(find.text('Enter your business name'), findsOneWidget);
      expect(find.text('Choose one'), findsOneWidget);
    });

    testWidgets('invalid WhatsApp number is caught before the server', (
      tester,
    ) async {
      await pump(tester, (p) async {
        calls.add(p);
        return serverRow(p);
      });
      await tester.enterText(input('Business name'), 'Sana Bakes');
      await tester.tap(find.text('Bakery'));
      await tester.enterText(input('WhatsApp number'), '123');
      await tapNext(tester);
      expect(find.text('Enter a valid mobile number'), findsOneWidget);
      expect(calls, isEmpty);
    });

    testWidgets('normalizes the number to E.164 and creates the business', (
      tester,
    ) async {
      await pump(tester, (p) async {
        calls.add(p);
        return serverRow(p);
      });
      await tester.enterText(input('Business name'), 'Sana Bakes');
      await tester.tap(find.text('Food & catering'));
      await tester.enterText(input('WhatsApp number'), '0300 1234567');
      await tapNext(tester);
      expect(calls.single['p_whatsapp_phone'], '+923001234567');
      expect(calls.single['p_type'], 'food');
      expect(find.text('stub:${Routes.onboardingProducts}'), findsOneWidget);
    });

    testWidgets('offline shows a clear message', (tester) async {
      await pump(tester, (_) => throw const SocketException('down'));
      await tester.enterText(input('Business name'), 'Sana Bakes');
      await tester.tap(find.text('Other'));
      await tapNext(tester);
      expect(find.textContaining('need internet'), findsOneWidget);
    });
  });
}
