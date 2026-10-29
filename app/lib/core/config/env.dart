import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Deployment environment, from the `ENV` define.
enum AppEnv { dev, prod }

/// Thrown when the `--dart-define-from-file` values are missing or invalid.
///
/// The message names the offending keys only, never their values.
class EnvException implements Exception {
  const EnvException(this.problems);

  final List<String> problems;

  @override
  String toString() =>
      'EnvException: app config is incomplete. Run with '
      '--dart-define-from-file=env/dev.json (see env/example.json).\n'
      '${problems.map((p) => '  - $p').join('\n')}';
}

/// Build-time app configuration (ARCH §11, SEC §8).
///
/// Values come from `--dart-define-from-file=env/<env>.json`. Only public
/// values belong here; server secrets never reach the app.
class Env {
  const Env({
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.googleWebClientId,
    required this.env,
  });

  /// Reads and validates the compile-time defines.
  factory Env.fromDefines() => Env.parse(
    supabaseUrl: const String.fromEnvironment('SUPABASE_URL'),
    supabaseAnonKey: const String.fromEnvironment('SUPABASE_ANON_KEY'),
    googleWebClientId: const String.fromEnvironment('GOOGLE_WEB_CLIENT_ID'),
    env: const String.fromEnvironment('ENV'),
  );

  /// Validates raw values, throwing [EnvException] listing every problem.
  factory Env.parse({
    required String supabaseUrl,
    required String supabaseAnonKey,
    required String googleWebClientId,
    required String env,
  }) {
    final problems = <String>[];
    void requireValue(String key, String value) {
      if (value.trim().isEmpty) problems.add('$key is missing');
    }

    requireValue('SUPABASE_URL', supabaseUrl);
    requireValue('SUPABASE_ANON_KEY', supabaseAnonKey);
    requireValue('GOOGLE_WEB_CLIENT_ID', googleWebClientId);
    requireValue('ENV', env);

    final appEnv = AppEnv.values.where((e) => e.name == env).firstOrNull;
    if (env.isNotEmpty && appEnv == null) {
      problems.add('ENV must be one of ${AppEnv.values.map((e) => e.name)}');
    }

    final uri = Uri.tryParse(supabaseUrl);
    if (supabaseUrl.isNotEmpty) {
      final httpAllowed = appEnv == AppEnv.dev;
      final validScheme =
          uri?.scheme == 'https' || (httpAllowed && uri?.scheme == 'http');
      if (uri == null || !uri.hasAuthority || !validScheme) {
        problems.add(
          'SUPABASE_URL must be an https URL (http allowed only in dev)',
        );
      }
    }

    if (problems.isNotEmpty) throw EnvException(problems);

    return Env(
      supabaseUrl: supabaseUrl,
      supabaseAnonKey: supabaseAnonKey,
      googleWebClientId: googleWebClientId,
      env: appEnv!,
    );
  }

  final String supabaseUrl;
  final String supabaseAnonKey;
  final String googleWebClientId;
  final AppEnv env;

  bool get isProd => env == AppEnv.prod;

  /// False until a real Google OAuth client is set; the button stays hidden.
  bool get googleSignInReady =>
      googleWebClientId.isNotEmpty &&
      !googleWebClientId.startsWith('placeholder');
}

/// The validated [Env]; overridden in `bootstrap()`.
final envProvider = Provider<Env>(
  (ref) => throw UnimplementedError('envProvider must be overridden'),
);

/// Whether to show "Continue with Google" (see [Env.googleSignInReady]).
final googleSignInReadyProvider = Provider<bool>(
  (ref) => ref.watch(envProvider).googleSignInReady,
);
