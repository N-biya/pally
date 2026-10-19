import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/auth/secure_auth_storage.dart';
import 'package:parchi/core/config/constants.dart';
import 'package:parchi/core/config/env.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/db_key_store.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/features/capture/application/capture_worker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';

/// Starts the app: binding, error handlers, timezone, Supabase, encrypted
/// DB, then
/// [runApp] inside a [ProviderScope].
Future<void> bootstrap(Widget Function() builder) async {
  WidgetsFlutterBinding.ensureInitialized();
  _installErrorHandlers();
  _registerFontLicenses();

  // Fails fast with the list of missing keys if env/*.json was not passed.
  final env = Env.fromDefines();

  tz_data.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation(businessTimeZone));

  await Supabase.initialize(
    url: env.supabaseUrl,
    // The anon key is Supabase's "publishable" key; same value, new name.
    publishableKey: env.supabaseAnonKey,
    debug: false,
    authOptions: const FlutterAuthClientOptions(
      localStorage: SecureSessionStorage(),
      pkceAsyncStorage: SecurePkceStorage(),
    ),
  );

  // Background reading of shared orders queued while offline (CAP-03).
  await Workmanager().initialize(captureWorkerDispatcher);

  final keys = DbKeyStore();
  final db = await openEncryptedDatabase(keys: keys);

  // Loaded before runApp so the saved theme applies on the first frame.
  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        envProvider.overrideWithValue(env),
        sharedPreferencesProvider.overrideWithValue(prefs),
        dbKeyStoreProvider.overrideWithValue(keys),
        appDatabaseProvider.overrideWith(() => DatabaseController(db)),
      ],
      child: builder(),
    ),
  );
}

/// Logs uncaught errors. Only the error and stack trace are logged — never
/// app data such as messages, phone numbers or addresses (SEC §8).
void _installErrorHandlers() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    _logError(details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    _logError(error, stack);
    return true;
  };
}

void _logError(Object error, StackTrace? stack) {
  // Crash reporting is opt-in (ARCH §2) and not wired yet.
  if (kReleaseMode) return;
  developer.log(
    'Uncaught error',
    name: 'parchi',
    error: error,
    stackTrace: stack,
  );
}

/// OFL requires the license to ship with the bundled fonts; this shows them
/// on Flutter's licenses page.
void _registerFontLicenses() {
  const fonts = {
    'Fraunces': 'Fraunces',
    'InstrumentSans': 'Instrument Sans',
    'IBMPlexMono': 'IBM Plex Mono',
    'NotoNastaliqUrdu': 'Noto Nastaliq Urdu',
  };
  LicenseRegistry.addLicense(() async* {
    for (final MapEntry(key: file, value: name) in fonts.entries) {
      final text = await rootBundle.loadString(
        'assets/fonts/LICENSES/$file-OFL.txt',
      );
      yield LicenseEntryWithLineBreaks([name], text);
    }
  });
}
