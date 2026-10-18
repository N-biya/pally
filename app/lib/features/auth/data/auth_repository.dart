import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/env.dart';
import 'package:parchi/features/auth/data/google_id_token_source.dart';
import 'package:parchi/features/auth/domain/auth_failure.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// All sign-in methods (SEC §2). Methods throw [AuthFailureException] with
/// a friendly [AuthFailure]; raw errors (which may include emails) are
/// never surfaced.
class AuthRepository {
  AuthRepository(this._auth, {required GoogleIdTokenSource google})
    : _google = google;

  final GoTrueClient _auth;
  final GoogleIdTokenSource _google;

  Session? get currentSession => _auth.currentSession;
  User? get currentUser => _auth.currentUser;
  Stream<AuthState> get authStateChanges => _auth.onAuthStateChange;

  /// Native Google account picker → Supabase session (AUTH-02).
  Future<void> signInWithGoogle() async {
    final token = await _google.obtain();
    await _guard(
      () => _auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: token.idToken,
        nonce: token.rawNonce,
      ),
    );
  }

  /// Email sign-up; Supabase sends a confirmation link (AUTH-03).
  Future<void> signUpWithEmail(String email, String password) => _guard(
    () => _auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: AuthLinks.callback,
    ),
  );

  Future<void> signInWithEmail(String email, String password) => _guard(
    () => _auth.signInWithPassword(email: email.trim(), password: password),
  );

  Future<void> resendConfirmation(String email) => _guard(
    () => _auth.resend(
      type: OtpType.signup,
      email: email.trim(),
      emailRedirectTo: AuthLinks.callback,
    ),
  );

  /// Emails a reset link that opens `parchi://app/auth/reset`.
  Future<void> requestPasswordReset(String email) => _guard(
    () => _auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: AuthLinks.reset,
    ),
  );

  /// Sets a new password while in the recovery session from the link.
  Future<void> updatePassword(String password) =>
      _guard(() => _auth.updateUser(UserAttributes(password: password)));

  /// Ends the session on this phone (default local scope: works offline). Full local cleanup
  /// is `SignOutService`'s job.
  Future<void> signOut() => _guard(_auth.signOut);

  /// Runs [action], translating every error into an [AuthFailure].
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AuthFailureException {
      rethrow;
    } on AuthException catch (e) {
      throw AuthFailureException(mapAuthError(e));
    } on SocketException {
      throw const AuthFailureException(AuthFailure.network);
    } on TimeoutException {
      throw const AuthFailureException(AuthFailure.network);
    }
  }

  /// Supabase error codes → [AuthFailure] (stable codes, not messages).
  static AuthFailure mapAuthError(AuthException e) {
    if (e is AuthRetryableFetchException) return AuthFailure.network;
    return switch (e.code) {
      'invalid_credentials' => AuthFailure.invalidCredentials,
      'email_not_confirmed' => AuthFailure.emailNotConfirmed,
      'user_already_exists' || 'email_exists' => AuthFailure.emailInUse,
      'weak_password' => AuthFailure.weakPassword,
      'over_email_send_rate_limit' ||
      'over_request_rate_limit' => AuthFailure.rateLimited,
      _ => AuthFailure.unknown,
    };
  }
}

/// Deep links Supabase emails point at (`parchi://app/<route>`; Android
/// drops a custom scheme's host, so routes live in the path). Must match
/// `additional_redirect_urls` in supabase/config.toml.
abstract final class AuthLinks {
  static const callback = 'parchi://app/auth/callback';
  static const reset = 'parchi://app/auth/reset';
}

final googleIdTokenSourceProvider = Provider<GoogleIdTokenSource>(
  (ref) => NativeGoogleIdTokenSource(
    webClientId: ref.watch(envProvider).googleWebClientId,
  ),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    Supabase.instance.client.auth,
    google: ref.watch(googleIdTokenSourceProvider),
  ),
);
