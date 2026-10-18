/// Why an auth action failed, mapped to friendly copy in the UI.
/// Raw exception text (which may contain emails) is never shown or logged.
enum AuthFailure {
  /// The user backed out (closed the Google sheet). Not an error to show.
  cancelled,

  /// No connection or the server timed out.
  network,
  invalidCredentials,
  emailNotConfirmed,
  emailInUse,
  weakPassword,

  /// Too many attempts / emails; try again later.
  rateLimited,

  /// Google sign-in isn't available on this device (no Play services etc.).
  googleUnavailable,
  unknown,
}

class AuthFailureException implements Exception {
  const AuthFailureException(this.failure);

  final AuthFailure failure;

  @override
  String toString() => 'AuthFailureException(${failure.name})';
}
