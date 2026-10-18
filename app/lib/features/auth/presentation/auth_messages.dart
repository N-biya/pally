import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/features/auth/domain/auth_failure.dart';
import 'package:parchi/features/auth/domain/password_policy.dart';

/// Friendly copy for each [AuthFailure] (FE §9: short, warm, plain).
String authFailureMessage(AppLocalizations l10n, AuthFailure f) => switch (f) {
  AuthFailure.cancelled => '',
  AuthFailure.network => l10n.authErrNetwork,
  AuthFailure.invalidCredentials => l10n.authErrInvalidCredentials,
  AuthFailure.emailNotConfirmed => l10n.authErrEmailNotConfirmed,
  AuthFailure.emailInUse => l10n.authErrEmailInUse,
  AuthFailure.weakPassword => l10n.authErrWeakPassword,
  AuthFailure.rateLimited => l10n.authErrRateLimited,
  AuthFailure.googleUnavailable => l10n.authErrGoogleUnavailable,
  AuthFailure.unknown => l10n.authErrUnknown,
};

final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

/// Inline field errors; null when valid.
String? emailError(AppLocalizations l10n, String email) =>
    _email.hasMatch(email.trim()) ? null : l10n.authEmailInvalid;

String? passwordError(
  AppLocalizations l10n,
  String password, {
  String? email,
}) => switch (PasswordPolicy.check(password, email: email)) {
  PasswordProblem.tooShort => l10n.authPasswordShort,
  PasswordProblem.tooCommon => l10n.authPasswordCommon,
  null => null,
};
