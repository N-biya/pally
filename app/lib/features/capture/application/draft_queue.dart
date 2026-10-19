import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:parchi/core/settings/ai_settings.dart';
import 'package:parchi/features/capture/application/capture_worker.dart';
import 'package:parchi/features/capture/application/draft_processor.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/data/parse_client.dart';
import 'package:workmanager/workmanager.dart';

/// Reads queued drafts while the app is open (CAP-03): when a draft
/// arrives, and again when the network comes back. If drafts are still
/// waiting when it stops, a WorkManager job takes over in the background.
class DraftQueueRunner {
  DraftQueueRunner({
    required this.processor,
    required Stream<List<CaptureDraftStatus>> openDrafts,
    required Stream<bool> online,
    required this.scheduleBackground,
  }) {
    _subs
      ..add(
        openDrafts.listen((statuses) {
          if (!_offline && statuses.contains(CaptureDraftStatus.queued)) {
            unawaited(kick());
          }
        }),
      )
      ..add(
        online.listen((up) {
          _offline = !up;
          if (up) unawaited(kick());
        }),
      );
  }

  final DraftProcessor processor;
  final Future<void> Function() scheduleBackground;
  final _subs = <StreamSubscription<Object?>>[];
  bool _offline = false;
  Future<void>? _running;

  /// Runs the queue unless it's already running.
  Future<void> kick() =>
      _running ??= _run().whenComplete(() => _running = null);

  Future<void> _run() async {
    await processor.runQueue();
    if ((await processor.drafts.queued()).isNotEmpty) {
      // Still queued means offline: retry when connected, even if closed.
      _offline = true;
      await scheduleBackground();
    }
  }

  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
  }
}

/// Asks WorkManager to read queued drafts once the phone is online, even
/// if the app is closed (CAP-03, ARCH §6.7). Replaces any pending run.
Future<void> scheduleCaptureWork() => Workmanager().registerOneOffTask(
  captureTask,
  captureTask,
  constraints: Constraints(networkType: NetworkType.connected),
  existingWorkPolicy: ExistingWorkPolicy.replace,
  backoffPolicy: BackoffPolicy.exponential,
);

/// Lives while signed in with a business; watched by the app root.
final draftQueueProvider = Provider<DraftQueueRunner?>((ref) {
  if (ref.watch(appStartProvider) != AppStart.ready) return null;
  final drafts = ref.watch(captureDraftRepositoryProvider);
  final runner = DraftQueueRunner(
    processor: DraftProcessor(
      drafts: drafts,
      client: ref.watch(parseClientProvider),
      aiEnabled: () => ref.read(aiReadingEnabledProvider),
    ),
    openDrafts: drafts.watchOpen().map(
      (rows) => [for (final r in rows) r.status],
    ),
    online: Connectivity().onConnectivityChanged.map(
      (r) => r.any((c) => c != ConnectivityResult.none),
    ),
    scheduleBackground: scheduleCaptureWork,
  );
  ref.onDispose(() => unawaited(runner.dispose()));
  return runner;
});
