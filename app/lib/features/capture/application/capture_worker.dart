import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/l10n/generated/app_localizations.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/settings/ai_settings.dart';
import 'package:parchi/features/capture/application/draft_processor.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/data/parse_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// WorkManager task name for reading queued drafts.
const captureTask = 'parchi.capture.queue';

/// The capture part of the background job (CAP-03): reads the queue and
/// notifies if any order is ready to review. Returns false while drafts
/// are still queued, so WorkManager retries later.
Future<bool> runCaptureQueue(AppDatabase db, SharedPreferences prefs) async {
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
  return (await drafts.queued()).isEmpty;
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
