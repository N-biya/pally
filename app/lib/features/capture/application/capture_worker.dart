import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/notifications/notifications.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/settings/ai_settings.dart';
import 'package:parchi/features/capture/application/draft_processor.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/data/parse_client.dart';
import 'package:parchi/features/reminders/reminder_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// WorkManager task name for reading queued drafts.
const captureTask = 'parchi.capture.queue';

/// The capture part of the background job (CAP-03): reads the queue and
/// notifies if any order is ready to review or failed (REM-04). Returns false while drafts
/// are still queued, so WorkManager retries later.
///
/// [client] and [notifications] default to the real ones; QA-02 passes fakes.
Future<bool> runCaptureQueue(
  AppDatabase db,
  SharedPreferences prefs, {
  ParseClient? client,
  AppNotifications? notifications,
}) async {
  final drafts = CaptureDraftRepository(db);
  final before = {for (final d in await drafts.queued()) d.id};
  await DraftProcessor(
    drafts: drafts,
    client: client ?? SupabaseParseClient(Supabase.instance.client).parse,
    aiEnabled: () => prefs.getBool(AiReadingEnabled.key) ?? true,
  ).runQueue();
  final ready = <String>[];
  var failed = 0;
  for (final id in before) {
    final d = await drafts.get(id);
    if (d?.status == CaptureDraftStatus.readyForReview) ready.add(id);
    if (d?.status == CaptureDraftStatus.failed) failed++;
  }
  if (ReminderSettings.fromPrefs(prefs).captureOn) {
    await notifyCaptureResults(
      prefs,
      ready: ready,
      failed: failed,
      notifications: notifications,
    );
  }
  return (await drafts.queued()).isEmpty;
}

/// REM-04: "orders ready to check" (one → its review screen, several →
/// the queue) and "couldn't read" (→ the queue).
Future<void> notifyCaptureResults(
  SharedPreferences prefs, {
  required List<String> ready,
  required int failed,
  AppNotifications? notifications,
}) async {
  if (ready.isEmpty && failed == 0) return;
  final l10n = l10nFromPrefs(prefs);
  final n = notifications ?? AppNotifications();
  await n.init();
  if (ready.isNotEmpty) {
    await n.show(
      id: NotifyIds.draftsReady,
      channel: NotifyChannel.capture,
      l10n: l10n,
      title: l10n.notifyDraftsReadyTitle,
      body: l10n.notifyDraftsReadyBody(ready.length),
      route: ready.length == 1
          ? Routes.captureReview(ready.single)
          : Routes.captureQueue,
    );
  }
  if (failed > 0) {
    await n.show(
      id: NotifyIds.draftsFailed,
      channel: NotifyChannel.capture,
      l10n: l10n,
      title: l10n.notifyDraftsFailedTitle,
      body: l10n.notifyDraftsFailedBody(failed),
      route: Routes.captureQueue,
    );
  }
}
