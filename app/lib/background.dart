import 'package:flutter/widgets.dart';
import 'package:parchi/core/auth/secure_auth_storage.dart';
import 'package:parchi/core/config/constants.dart';
import 'package:parchi/core/config/env.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/db_key_store.dart';
import 'package:parchi/core/sync/sync_controller.dart';
import 'package:parchi/core/sync/sync_remote.dart';
import 'package:parchi/core/sync/sync_scheduler.dart';
import 'package:parchi/features/capture/application/capture_worker.dart';
import 'package:parchi/features/reminders/summaries.dart';
import 'package:parchi/features/requests/data/request_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';

/// WorkManager entry point (registered in bootstrap; Android allows one).
/// Runs in its own isolate: sets up Supabase and the encrypted DB, then
/// the task that fired — reading queued shares (CAP-03), the periodic
/// sync (SYNC-03) or a daily summary (REM-02). Signed out: nothing to do.
@pragma('vm:entry-point')
void backgroundDispatcher() {
  Workmanager().executeTask((task, _) async {
    const tasks = {captureTask, syncTask, morningTask, eveningTask};
    if (!tasks.contains(task)) return true;
    WidgetsFlutterBinding.ensureInitialized();
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation(businessTimeZone));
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
    if (Supabase.instance.client.auth.currentSession == null) return true;

    final prefs = await SharedPreferences.getInstance();
    final db = await openEncryptedDatabase(keys: DbKeyStore());
    try {
      if (task == captureTask) return await runCaptureQueue(db, prefs);
      if (task == morningTask || task == eveningTask) {
        return await runSummary(task, db, prefs);
      }
      final ok = await runSync(
        db,
        SupabaseSyncRemote(Supabase.instance.client),
      );
      await notifyNewRequests(Supabase.instance.client, prefs);
      if (ok) {
        await prefs.setString(
          SyncController.lastSyncedKey,
          DateTime.now().toUtc().toIso8601String(),
        );
      }
      return true; // periodic: the next run comes anyway
    } finally {
      await db.close();
    }
  });
}
