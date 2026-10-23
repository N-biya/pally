import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:parchi/features/auth/application/sign_out.dart';
import 'package:parchi/features/auth/data/auth_repository.dart';
import 'package:parchi/features/auth/domain/auth_failure.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum DeleteOutcome {
  deleted,

  /// The seller closed the Google sheet; nothing happened.
  cancelled,
  wrongPassword,
  offline,

  /// The server wants a fresher sign-in (took longer than 10 minutes).
  reauthRequired,
  failed,
}

/// How the seller signs in, which decides how to re-authenticate.
enum SignInMethod { google, email }

/// Calls `delete-account` and returns the HTTP status (200 on success).
typedef DeleteAccountCall = Future<int> Function();

/// Account deletion (SET-07, SEC §9): re-authenticate, call the
/// `delete-account` edge function, then wipe the phone exactly as sign-out
/// does. Signing out moves the router to the sign-in screen.
class AccountDeletion {
  AccountDeletion(this._ref, {DeleteAccountCall? call})
    : _call = call ?? _invoke;

  final Ref _ref;
  final DeleteAccountCall _call;

  AuthRepository get _auth => _ref.read(authRepositoryProvider);

  SignInMethod get method =>
      _auth.currentUser?.appMetadata['provider'] == 'google'
      ? SignInMethod.google
      : SignInMethod.email;

  /// [password] is required for email accounts.
  Future<DeleteOutcome> delete({String? password}) async {
    try {
      if (method == SignInMethod.google) {
        await _auth.signInWithGoogle();
      } else {
        final email = _auth.currentUser?.email;
        if (email == null || password == null) return DeleteOutcome.failed;
        await _auth.signInWithEmail(email, password);
      }
    } on AuthFailureException catch (e) {
      return switch (e.failure) {
        AuthFailure.cancelled => DeleteOutcome.cancelled,
        AuthFailure.invalidCredentials => DeleteOutcome.wrongPassword,
        AuthFailure.network => DeleteOutcome.offline,
        _ => DeleteOutcome.failed,
      };
    }

    final int status;
    try {
      status = await _call();
    } on SocketException {
      return DeleteOutcome.offline;
    } on http.ClientException {
      return DeleteOutcome.offline;
    } on TimeoutException {
      return DeleteOutcome.offline;
    }
    // 401 after a re-auth means the user is already gone: an earlier try
    // finished on the server but the answer never arrived.
    if (status == 200 || status == 401) {
      await _ref.read(signOutServiceProvider).signOut();
      return DeleteOutcome.deleted;
    }
    return status == 403 ? DeleteOutcome.reauthRequired : DeleteOutcome.failed;
  }

  static Future<int> _invoke() async {
    try {
      final res = await Supabase.instance.client.functions
          .invoke('delete-account')
          .timeout(const Duration(seconds: 40));
      return res.status;
    } on FunctionException catch (e) {
      return e.status;
    }
  }
}

final accountDeletionProvider = Provider<AccountDeletion>(AccountDeletion.new);
