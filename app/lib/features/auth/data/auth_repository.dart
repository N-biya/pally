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
