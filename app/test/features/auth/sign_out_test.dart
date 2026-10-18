import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:parchi/app.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/mappers/business_mappers.dart';
import 'package:parchi/features/auth/application/sign_out.dart';
import 'package:parchi/features/more/presentation/more_screen.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/fake_auth.dart';
import '../../helpers/sample_models.dart';

/// Records wipes and swaps in a fresh in-memory DB (no files in tests).
class _TestDb extends DatabaseController {
  _TestDb(super.initial, this.log);
  final List<String> log;

  @override
  Future<void> wipeAndReopen({
    Future<AppDatabase> Function()? open,
    Future<void> Function(AppDatabase db)? wipe,
  }) async {
    log.add('wipe-db');
    await state.close();
    state = inMemoryDatabase();
  }
}

void main() {
  late List<String> log;
  late MockAuthRepository auth;
  late AppDatabase db;

  setUp(() async {
    log = [];
    auth = fakeAuthRepository().repo;
    when(() => auth.signOut()).thenAnswer((_) async => log.add('auth-signout'));
    db = inMemoryDatabase();
    await db
        .into(db.businesses)
        .insert(fullBusiness().copyWith(deletedAt: null).toRow());
  });

  ProviderContainer container(SignOutService Function(Ref ref) build) {
    final c = ProviderContainer(
      overrides: [
        ...authOverrides(auth),
        appDatabaseProvider.overrideWith(() => _TestDb(db, log)),
        signOutServiceProvider.overrideWith(build),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> Function() step(String name, {bool fail = false}) => () async {
    log.add(name);
    if (fail) throw Exception('boom');
  };

  test('wipes everything, then ends the session last', () async {
    final c = container(
      (ref) => SignOutService(
        ref,
        cancelNotifications: step('notifications'),
        deleteCaptureFiles: step('capture'),
        clearPkce: step('pkce'),
        signOutGoogle: step('google'),
      ),
    );
    c.read(currentBusinessIdProvider.notifier).set(bizId);
    final before = c.read(appDatabaseProvider);

    await c.read(signOutServiceProvider).signOut();

    expect(log, [
      'notifications',
      'capture',
      'pkce',
      'google',
      'wipe-db',
      'auth-signout',
    ]);
    expect(c.read(currentBusinessIdProvider), isNull);
    final after = c.read(appDatabaseProvider);
    expect(after, isNot(same(before)));
    expect(await after.select(after.businesses).get(), isEmpty);
  });

  test('a failing cleanup step does not stop the wipe or sign-out', () async {
    final c = container(
      (ref) => SignOutService(
        ref,
        cancelNotifications: step('notifications', fail: true),
        deleteCaptureFiles: step('capture', fail: true),
        clearPkce: step('pkce'),
        signOutGoogle: step('google', fail: true),
      ),
    );
    await c.read(signOutServiceProvider).signOut();
    expect(log, containsAllInOrder(['pkce', 'wipe-db', 'auth-signout']));
  });

  testWidgets('More → Sign out asks twice, then signs out', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    var signedOut = 0;
    final container = ProviderContainer(
      overrides: [
        ...await appOverrides(auth: auth),
        signOutServiceProvider.overrideWith(
          (ref) => _CountingSignOut(ref, () => signedOut++),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ParchiApp()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.byType(MoreScreen), findsOneWidget);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsOneWidget);
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();
    expect(signedOut, 0, reason: 'needs a second tap');
    await tester.tap(find.text('Tap again to confirm'));
    await tester.pumpAndSettle();
    expect(signedOut, 1);
  });
}

class _CountingSignOut extends SignOutService {
  _CountingSignOut(super.ref, this.onSignOut);
  final VoidCallback onSignOut;

  @override
  Future<void> signOut() async => onSignOut();
}
