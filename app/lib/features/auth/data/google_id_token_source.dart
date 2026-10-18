import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:parchi/features/auth/domain/auth_failure.dart';

/// A Google ID token plus the raw nonce Supabase needs to verify it.
typedef GoogleIdToken = ({String idToken, String rawNonce});

/// Gets a Google ID token from the native account picker (SEC §2).
abstract interface class GoogleIdTokenSource {
  Future<GoogleIdToken> obtain();
  Future<void> signOut();
}

/// `google_sign_in` 7 implementation. Google receives the SHA-256 of a
/// random nonce; Supabase gets the raw nonce and checks they match, which
/// stops a stolen ID token being replayed.
///
/// `GoogleSignIn.initialize` may run only once per process, so the nonce is
/// fixed per app session.
class NativeGoogleIdTokenSource implements GoogleIdTokenSource {
  NativeGoogleIdTokenSource({required this.webClientId, Random? random})
    : _random = random ?? Random.secure();

  /// OAuth *web* client id (Supabase verifies tokens issued for it).
  final String webClientId;
  final Random _random;

  Future<void>? _init;
  late final String _rawNonce = _newNonce();

  String _newNonce() =>
      base64Url.encode(List.generate(32, (_) => _random.nextInt(256)));

  static String hashNonce(String raw) =>
      sha256.convert(utf8.encode(raw)).toString();

  Future<void> _ensureInitialized() => _init ??= GoogleSignIn.instance
      .initialize(serverClientId: webClientId, nonce: hashNonce(_rawNonce));

  @override
  Future<GoogleIdToken> obtain() async {
    try {
      await _ensureInitialized();
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AuthFailureException(AuthFailure.unknown);
      }
      return (idToken: idToken, rawNonce: _rawNonce);
    } on GoogleSignInException catch (e) {
      throw AuthFailureException(mapGoogleError(e.code));
    }
  }

  @override
  Future<void> signOut() async {
    await _ensureInitialized();
    await GoogleSignIn.instance.signOut();
  }

  static AuthFailure mapGoogleError(GoogleSignInExceptionCode code) =>
      switch (code) {
        GoogleSignInExceptionCode.canceled ||
        GoogleSignInExceptionCode.interrupted => AuthFailure.cancelled,
        GoogleSignInExceptionCode.uiUnavailable ||
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          AuthFailure.googleUnavailable,
        _ => AuthFailure.unknown,
      };
}
