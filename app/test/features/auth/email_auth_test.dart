import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:parchi/features/auth/data/auth_repository.dart';
import 'package:parchi/features/auth/data/google_id_token_source.dart';
import 'package:parchi/features/auth/domain/auth_failure.dart';
import 'package:parchi/features/auth/domain/password_policy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockAuth extends Mock implements GoTrueClient {}

class _MockGoogle extends Mock implements GoogleIdTokenSource {}

void main() {
  group('PasswordPolicy', () {
    PasswordProblem? check(String p, [String? email]) =>
        PasswordPolicy.check(p, email: email);

    test('minimum 8 characters', () {
      expect(check(r'Ab3$xyz'), PasswordProblem.tooShort);
      expect(check('Kh@rif-mango-9'), isNull);
    });

    test('common passwords rejected, case-insensitively', () {
      for (final p in [
        'password',
        'PASSWORD1',
        '12345678',
        'Pakistan123',
        'bismillah786',
        'qwertyuiop',
      ]) {
        expect(check(p), PasswordProblem.tooCommon, reason: p);
      }
    });

    test('repeats and straight sequences rejected', () {
      expect(check('aaaaaaaaa'), PasswordProblem.tooCommon);
      expect(check('abcdefgh'), PasswordProblem.tooCommon);
      expect(check('87654321'), PasswordProblem.tooCommon);
    });

    test('password containing the email name rejected', () {
      expect(
        check('ayesha2026!', 'ayesha@example.com'),
        PasswordProblem.tooCommon,
      );
      expect(check('ayesha2026!', 'bo@example.com'), isNull);
    });
  });

  group('AuthRepository email', () {
    late _MockAuth auth;
    late AuthRepository repo;

    setUpAll(() {
      registerFallbackValue(OtpType.signup);
      registerFallbackValue(UserAttributes());
    });

    setUp(() {
      auth = _MockAuth();
      repo = AuthRepository(auth, google: _MockGoogle());
    });

    test('sign-up trims the email and uses the callback deep link', () async {
      when(
        () => auth.signUp(
          email: any(named: 'email'),
          password: any(named: 'password'),
          emailRedirectTo: any(named: 'emailRedirectTo'),
        ),
      ).thenAnswer((_) async => AuthResponse());
      await repo.signUpWithEmail('  sana@example.com ', 'Kh@rif-mango-9');
      verify(
        () => auth.signUp(
          email: 'sana@example.com',
          password: 'Kh@rif-mango-9',
          emailRedirectTo: 'parchi://app/auth/callback',
        ),
      ).called(1);
    });

    test('resend and reset use the matching deep links', () async {
      when(
        () => auth.resend(
          type: any(named: 'type'),
          email: any(named: 'email'),
          emailRedirectTo: any(named: 'emailRedirectTo'),
        ),
      ).thenAnswer((_) async => ResendResponse());
      when(
        () => auth.resetPasswordForEmail(
          any(),
          redirectTo: any(named: 'redirectTo'),
        ),
      ).thenAnswer((_) async {});

      await repo.resendConfirmation('sana@example.com');
      await repo.requestPasswordReset('sana@example.com');

      verify(
        () => auth.resend(
          type: OtpType.signup,
          email: 'sana@example.com',
          emailRedirectTo: AuthLinks.callback,
        ),
      ).called(1);
      verify(
        () => auth.resetPasswordForEmail(
          'sana@example.com',
          redirectTo: AuthLinks.reset,
        ),
      ).called(1);
    });

    test('Supabase error codes map to friendly failures', () {
      AuthFailure m(String code) =>
          AuthRepository.mapAuthError(AuthException('x', code: code));
      expect(m('invalid_credentials'), AuthFailure.invalidCredentials);
      expect(m('email_not_confirmed'), AuthFailure.emailNotConfirmed);
      expect(m('user_already_exists'), AuthFailure.emailInUse);
      expect(m('email_exists'), AuthFailure.emailInUse);
      expect(m('weak_password'), AuthFailure.weakPassword);
      expect(m('over_email_send_rate_limit'), AuthFailure.rateLimited);
      expect(m('over_request_rate_limit'), AuthFailure.rateLimited);
    });

    test('wrong password surfaces as invalidCredentials', () async {
      when(
        () => auth.signInWithPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenThrow(const AuthException('nope', code: 'invalid_credentials'));
      await expectLater(
        repo.signInWithEmail('a@b.co', 'x'),
        throwsA(
          isA<AuthFailureException>().having(
            (e) => e.failure,
            'failure',
            AuthFailure.invalidCredentials,
          ),
        ),
      );
    });

    test('updatePassword sends only the password', () async {
      when(() => auth.updateUser(any())).thenAnswer(
        (_) async => UserResponse.fromJson({}),
      );
      await repo.updatePassword('Kh@rif-mango-9');
      final sent =
          verify(() => auth.updateUser(captureAny())).captured.single
              as UserAttributes;
      expect(sent.password, 'Kh@rif-mango-9');
      expect(sent.email, isNull);
    });
  });
}
