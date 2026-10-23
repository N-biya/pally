import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/features/auth/application/sign_out.dart';
import 'package:parchi/features/auth/data/auth_repository.dart';
import 'package:parchi/features/auth/domain/auth_failure.dart';
import 'package:parchi/features/settings/application/account_deletion.dart';
import 'package:parchi/features/settings/presentation/delete_account_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

class _MockSignOut extends Mock implements SignOutService {}

User _user(String provider) => User(
  id: 'u1',
  appMetadata: {'provider': provider},
  userMetadata: const {},
  aud: 'authenticated',
  email: 'seller@example.com',
  createdAt: '2026-10-01T00:00:00Z',
);

void main() {
  late MockAuthRepository auth;
  late _MockSignOut signOut;

  ProviderContainer container(Future<int> Function() call) {
    final c = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        signOutServiceProvider.overrideWithValue(signOut),
        accountDeletionProvider.overrideWith(
          (ref) => AccountDeletion(ref, call: call),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    auth = fakeAuthRepository().repo;
    signOut = _MockSignOut();
    when(() => signOut.signOut()).thenAnswer((_) async {});
    when(() => auth.currentUser).thenReturn(_user('email'));
    when(() => auth.signInWithEmail(any(), any())).thenAnswer((_) async {});
    when(() => auth.signInWithGoogle()).thenAnswer((_) async {});
  });

  test('email: re-auth with password, delete, then wipe locally', () async {
    final calls = <String>[];
    final c = container(() async {
      calls.add('delete');
      return 200;
    });
    final d = c.read(accountDeletionProvider);
    expect(d.method, SignInMethod.email);
    expect(await d.delete(password: 'pw'), DeleteOutcome.deleted);
    verify(() => auth.signInWithEmail('seller@example.com', 'pw')).called(1);
    expect(calls, ['delete']);
    verify(() => signOut.signOut()).called(1);
  });

  test('google: re-auth through the account picker', () async {
    when(() => auth.currentUser).thenReturn(_user('google'));
    final c = container(() async => 200);
    final d = c.read(accountDeletionProvider);
    expect(d.method, SignInMethod.google);
    expect(await d.delete(), DeleteOutcome.deleted);
    verify(() => auth.signInWithGoogle()).called(1);
  });

  test('wrong password or cancelled picker: server never called', () async {
    var called = false;
    final c = container(() async {
      called = true;
      return 200;
    });
    when(() => auth.signInWithEmail(any(), any())).thenThrow(
      const AuthFailureException(AuthFailure.invalidCredentials),
    );
    expect(
      await c.read(accountDeletionProvider).delete(password: 'x'),
      DeleteOutcome.wrongPassword,
    );

    when(() => auth.currentUser).thenReturn(_user('google'));
    when(
      () => auth.signInWithGoogle(),
    ).thenThrow(const AuthFailureException(AuthFailure.cancelled));
    expect(
      await c.read(accountDeletionProvider).delete(),
      DeleteOutcome.cancelled,
    );
    expect(called, isFalse);
    verifyNever(() => signOut.signOut());
  });

  test('401 after re-auth means already deleted: still wipes', () async {
    final c = container(() async => 401);
    expect(
      await c.read(accountDeletionProvider).delete(password: 'pw'),
      DeleteOutcome.deleted,
    );
    verify(() => signOut.signOut()).called(1);
  });

  test('server errors and offline keep local data', () async {
    for (final (call, outcome) in [
      (() async => 403, DeleteOutcome.reauthRequired),
      (() async => 500, DeleteOutcome.failed),
      (
        () => Future<int>.error(const SocketException('down')),
        DeleteOutcome.offline,
      ),
    ]) {
      final c = container(call);
      expect(
        await c.read(accountDeletionProvider).delete(password: 'pw'),
        outcome,
      );
    }
    verifyNever(() => signOut.signOut());
  });

  testWidgets('delete button needs the business name and password', (
    tester,
  ) async {
    var called = false;
    await pumpRouted(
      tester,
      const DeleteAccountScreen(),
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        signOutServiceProvider.overrideWithValue(signOut),
        accountDeletionProvider.overrideWith(
          (ref) => AccountDeletion(
            ref,
            call: () async {
              called = true;
              return 200;
            },
          ),
        ),
        currentBusinessProvider.overrideWith(
          (ref) => Stream.value(fullBusiness()),
        ),
      ],
    );
    final button = find.text('Delete my account');
    Future<void> tapDelete() async {
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byType(TextField).first, 'sweet tooth');
    await tester.enterText(find.byType(TextField).last, 'pw');
    await tester.pump();
    await tapDelete();
    expect(called, isFalse); // name doesn't match yet

    await tester.enterText(
      find.byType(TextField).first,
      ' sweet tooth bakes ',
    );
    await tester.pump();
    await tapDelete();
    expect(called, isTrue);
    verify(() => signOut.signOut()).called(1);
  });
}
