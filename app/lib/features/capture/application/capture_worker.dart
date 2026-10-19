import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:parchi/core/auth/secure_auth_storage.dart';
import 'package:parchi/core/config/env.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/db_key_store.dart';
import 'package:parchi/core/l10n/generated/app_localizations.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/settings/ai_settings.dart';
import 'package:parchi/features/capture/application/draft_processor.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/data/parse_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:workmanager/workmanager.dart';

/// WorkManager task name for reading queued drafts.
const captureTask = 'parchi.capture.queue';

/// WorkManager entry point (registered in bootstrap). Runs in its own
/// isolate: sets up Supabase and the encrypted DB, reads the queue, and
/// notifies if any order is ready to review.
@pragma('vm:entry-point')
void captureWorkerDispatcher() {
  Workmanager().executeTask((task, _) async {
    if (task != captureTask) return true;
    WidgetsFlutterBinding.ensureInitialized();
    tz_data.initializeTimeZones();
    final env = Env.fromDefines();
    await Supabase.initialize(
      url: env.supabaseUrl,
      publishableKey: env.supabaseAnonKey,
      debug: false,
      authOptions: const FlutterAuthClientOptions(
        localStorage: SecureSessionStorage(),
        pkceAsyncStorage: SecurePkceStorage(),
      ),
    );
    // Signed out: nothing to do; drafts wait for sign-in.
    if (Supabase.instance.client.auth.currentSession == null) return true;

    final prefs = await SharedPreferences.getInstance();
    final db = await openEncryptedDatabase(keys: DbKeyStore());
    try {
      final drafts = CaptureDraftRepository(db);
      final before = {for (final d in await drafts.queued()) d.id};
      await DraftProcessor(
        drafts: drafts,
        client: SupabaseParseClient(Supabase.instance.client).parse,
        aiEnabled: () => prefs.getBool(AiReadingEnabled.key) ?? true,
      ).runQueue();
      var ready = 0;
      for (final id in before) {
        final d = await drafts.get(id);
        if (d?.status == CaptureDraftStatus.readyForReview) ready++;
      }
      if (ready > 0) await _notify(ready, prefs);
      // Still queued → let WorkManager retry later.
      return (await drafts.queued()).isEmpty;
    } finally {
      await db.close();
    }
  });
}

Future<void> _notify(int count, SharedPreferences prefs) async {
  final l10n = lookupAppLocalizations(
    Locale(prefs.getString(LocaleController.key) == 'urdu' ? 'ur' : 'en'),
  );
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
  );
  await plugin.show(
    id: 4201,
    title: l10n.notifyDraftsReadyTitle,
    body: l10n.notifyDraftsReadyBody(count),
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        'capture',
        l10n.notifyChannelCapture,
      ),
    ),
  );
}
