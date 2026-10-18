import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/features/auth/application/auth_state.dart';
import 'package:parchi/features/auth/domain/auth_failure.dart';
import 'package:parchi/features/auth/presentation/reset_password_screen.dart';
import 'package:parchi/features/auth/presentation/sign_up_screen.dart';
import 'package:parchi/features/auth/presentation/verify_email_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/pump_widget.dart';

void main() {
  late MockAuthRepository repo;
  late StreamController<AuthState> events;

  setUp(() {
    final fake = fakeAuthRepository();
    repo = fake.repo;
    events = fake.events;
  });
  tearDown(() => events.close());

  Future<void> pump(WidgetTester tester, Widget screen) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await pumpThemed(
      tester,
      ProviderScope(
        overrides: [
          ...authOverrides(repo),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: screen,
      ),
    );
  }

  Finder field(String label) => find.descendant(
    of: find
        .ancestor(of: find.text(label), matching: find.byType(Column))
        .first,
    matching: find.byType(TextField),
  );

  group('SignUpScreen', () {
    testWidgets('validates locally before calling the server', (tester) async {
      await pump(tester, const SignUpScreen());
      await tester.enterText(field('Email'), 'not-an-email');
      await tester.enterText(field('Password'), 'password');
      await tester.enterText(field('Confirm password'), 'different1');
      await tester.tap(find.text('Create account').last);
      await tester.pump();

      expect(find.text('Enter a valid email'), findsOneWidget);
      expect(find.textContaining('too common'), findsOneWidget);
      expect(find.text("Passwords don't match"), findsOneWidget);
      verifyNever(() => repo.signUpWithEmail(any(), any()));
    });

    testWidgets('email already in use shows under the email field', (
      tester,
    ) async {
      when(() => repo.signUpWithEmail(any(), any())).thenThrow(
        const AuthFailureException(AuthFailure.emailInUse),
      );
      await pump(tester, const SignUpScreen());
      await tester.enterText(field('Email'), 'sana@example.com');
      await tester.enterText(field('Password'), 'Kh@rif-mango-9');
      await tester.enterText(field('Confirm password'), 'Kh@rif-mango-9');
      await tester.tap(find.text('Create account').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('already exists'), findsOneWidget);
    });
  });

  group('VerifyEmailScreen', () {
    testWidgets('resend is locked for 60 s, then sends', (tester) async {
      when(() => repo.resendConfirmation(any())).thenAnswer((_) async {});
      await pump(tester, const VerifyEmailScreen(email: 'sana@example.com'));
      expect(find.text('Resend in 60s'), findsOneWidget);

      await tester.pump(const Duration(seconds: 59));
      expect(find.text('Resend in 1s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Resend email'), findsOneWidget);

      await tester.tap(find.text('Resend email'));
      await tester.pump();
      verify(() => repo.resendConfirmation('sana@example.com')).called(1);
      await tester.pump();
      expect(find.text('Resend in 60s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 61));
    });
  });

  group('ResetPasswordScreen', () {
    testWidgets('request mode sends a reset link', (tester) async {
      when(() => repo.requestPasswordReset(any())).thenAnswer((_) async {});
      await pump(tester, const ResetPasswordScreen());
      await tester.enterText(find.byType(TextField), 'sana@example.com');
      await tester.tap(find.text('Send reset link'));
      await tester.pumpAndSettle();
      verify(() => repo.requestPasswordReset('sana@example.com')).called(1);
      expect(find.text('Email sent'), findsOneWidget);
    });

    testWidgets('recovery event switches to the new-password form', (
      tester,
    ) async {
      await pump(tester, const ResetPasswordScreen());
      // Start listening before the event arrives.
      ProviderScope.containerOf(
        tester.element(find.byType(ResetPasswordScreen)),
      ).read(passwordRecoveryProvider);
      events.add(const AuthState(AuthChangeEvent.passwordRecovery, null));
      await tester.pumpAndSettle();
      expect(find.text('Set a new password'), findsOneWidget);
    });
  });
}
