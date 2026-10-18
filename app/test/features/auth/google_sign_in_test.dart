import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mocktail/mocktail.dart';
import 'package:parchi/features/auth/data/auth_repository.dart';
import 'package:parchi/features/auth/data/google_id_token_source.dart';
import 'package:parchi/features/auth/domain/auth_failure.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockAuth extends Mock implements GoTrueClient {}

class _MockGoogle extends Mock implements GoogleIdTokenSource {}

void main() {
  late _MockAuth auth;
  late _MockGoogle google;
  late AuthRepository repo;

  setUpAll(() => registerFallbackValue(OAuthProvider.google));

  setUp(() {
    auth = _MockAuth();
    google = _MockGoogle();
    repo = AuthRepository(auth, google: google);
  });

  Matcher failsWith(AuthFailure f) => throwsA(
    isA<AuthFailureException>().having((e) => e.failure, 'failure', f),
  );

  test('passes the Google token and raw nonce to Supabase', () async {
    when(() => google.obtain()).thenAnswer(
      (_) async => (idToken: 'id-token', rawNonce: 'raw'),
    );
    when(
      () => auth.signInWithIdToken(
        provider: any(named: 'provider'),
        idToken: any(named: 'idToken'),
        nonce: any(named: 'nonce'),
      ),
    ).thenAnswer((_) async => AuthResponse());

    await repo.signInWithGoogle();

    verify(
      () => auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: 'id-token',
        nonce: 'raw',
      ),
    ).called(1);
  });

  test('cancelling the Google sheet never calls Supabase', () async {
    when(() => google.obtain()).thenThrow(
      const AuthFailureException(AuthFailure.cancelled),
    );
    await expectLater(
      repo.signInWithGoogle(),
      failsWith(AuthFailure.cancelled),
    );
    verifyNever(
      () => auth.signInWithIdToken(
        provider: any(named: 'provider'),
        idToken: any(named: 'idToken'),
        nonce: any(named: 'nonce'),
      ),
    );
  });

  test('network and server errors map to friendly failures', () async {
    when(() => google.obtain()).thenAnswer(
      (_) async => (idToken: 't', rawNonce: 'n'),
    );
    void serverThrows(Object error) => when(
      () => auth.signInWithIdToken(
        provider: any(named: 'provider'),
        idToken: any(named: 'idToken'),
        nonce: any(named: 'nonce'),
      ),
    ).thenThrow(error);

    serverThrows(const SocketException('offline'));
    await expectLater(repo.signInWithGoogle(), failsWith(AuthFailure.network));

    serverThrows(AuthRetryableFetchException(message: 'timeout'));
    await expectLater(repo.signInWithGoogle(), failsWith(AuthFailure.network));

    serverThrows(const AuthException('bad', code: 'something_new'));
    await expectLater(repo.signInWithGoogle(), failsWith(AuthFailure.unknown));
  });

  group('Google error codes', () {
    test('cancel and interrupt are silent cancels', () {
      expect(
        NativeGoogleIdTokenSource.mapGoogleError(
          GoogleSignInExceptionCode.canceled,
        ),
        AuthFailure.cancelled,
      );
      expect(
        NativeGoogleIdTokenSource.mapGoogleError(
          GoogleSignInExceptionCode.interrupted,
        ),
        AuthFailure.cancelled,
      );
    });

    test('config / UI problems mean Google is unavailable', () {
      for (final code in [
        GoogleSignInExceptionCode.uiUnavailable,
        GoogleSignInExceptionCode.clientConfigurationError,
        GoogleSignInExceptionCode.providerConfigurationError,
      ]) {
        expect(
          NativeGoogleIdTokenSource.mapGoogleError(code),
          AuthFailure.googleUnavailable,
        );
      }
    });
  });

  test('nonce hash is SHA-256 hex', () {
    expect(
      NativeGoogleIdTokenSource.hashNonce('abc'),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });
}
