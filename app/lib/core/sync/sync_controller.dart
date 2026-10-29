import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/outbox_dao.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:parchi/core/sync/product_photo_sync.dart';
import 'package:parchi/core/sync/proof_sync.dart';
import 'package:parchi/core/sync/pull_engine.dart';
import 'package:parchi/core/sync/push_engine.dart';
import 'package:parchi/core/sync/sync_remote.dart';

/// One sync: proof and product-picture uploads, push, then pull (ARCH §5). Returns whether
/// all finished.
/// Pull is safe after an incomplete push: rows with unpushed edits are
/// skipped.
Future<bool> runSync(AppDatabase db, SyncRemote remote) async {
  // Proofs first, so the payment rows push with storage keys.
  final proofs = await ProofSync(db: db, remote: remote).run();
  // A picture that fails waits for the next run; it never fails the sync.
  await ProductPhotoSync(db: db, remote: remote).run();
  final pushed = await PushEngine(db: db, remote: remote).push();
  try {
    await PullEngine(db: db, remote: remote).pull();
  } on SyncFailure {
    return false;
  }
  return pushed.complete && proofs;
}

/// What Settings → Sync and the SyncDot show about runs.
typedef SyncRun = ({bool running, DateTime? lastSyncedAt, bool lastFailed});

/// Runs syncs one at a time (concurrent requests share the run in flight)
/// and remembers the last success across launches.
class SyncController extends Notifier<SyncRun> {
  static const lastSyncedKey = 'sync.lastSyncedAt';

  Future<void>? _inFlight;

  @override
  SyncRun build() {
    final saved = ref.read(sharedPreferencesProvider).getString(lastSyncedKey);
    return (
      running: false,
      lastSyncedAt: saved == null ? null : DateTime.tryParse(saved),
      lastFailed: false,
    );
  }

  /// Syncs now unless signed out; returns when the run (or the one already
  /// running) ends.
  Future<void> sync() {
    if (ref.read(appStartProvider) != AppStart.ready) return Future.value();
    return _inFlight ??= _run().whenComplete(() => _inFlight = null);
  }

  Future<void> _run() async {
    state = (
      running: true,
      lastSyncedAt: state.lastSyncedAt,
      lastFailed: state.lastFailed,
    );
    var ok = false;
    try {
      ok = await runSync(
        ref.read(appDatabaseProvider),
        ref.read(syncRemoteProvider),
      );
    } on Object {
      ok = false;
    }
    final now = DateTime.now().toUtc();
    if (ok) {
      await ref
          .read(sharedPreferencesProvider)
          .setString(lastSyncedKey, now.toIso8601String());
    }
    state = (
      running: false,
      lastSyncedAt: ok ? now : state.lastSyncedAt,
      lastFailed: !ok,
    );
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncRun>(
  SyncController.new,
);

/// Outbox sizes: waiting to push, and rejected by the server.
final outboxCountsProvider = StreamProvider<({int pending, int failed})>((
  ref,
) {
  final db = ref.watch(appDatabaseProvider);
  final failed = db.outbox.failed;
  final count = db.outbox.id.count();
  return (db.selectOnly(db.outbox)
        ..addColumns([failed, count])
        ..groupBy([failed]))
      .watch()
      .map((rows) {
        var pending = 0;
        var bad = 0;
        for (final r in rows) {
          final n = r.read(count) ?? 0;
          if (r.read(failed) ?? false) {
            bad += n;
          } else {
            pending += n;
          }
        }
        return (pending: pending, failed: bad);
      });
});

/// Rejected outbox entries for Settings → Sync.
final failedSyncEntriesProvider = StreamProvider<List<OutboxEntry>>(
  (ref) => OutboxDao(ref.watch(appDatabaseProvider)).watchFailed(),
);

/// Whether the phone has a network (Wi-Fi or mobile). Not a guarantee of
/// internet, but enough for the banner and the "back online" trigger.
final onlineProvider = StreamProvider<bool>(
  (ref) => ref.watch(networkStatusProvider)(),
);

/// Opens a stream of network up/down: the current state first, then each
/// change. Swappable so tests (QA-02) can go offline and back.
final networkStatusProvider = Provider<Stream<bool> Function()>(
  (ref) => () async* {
    final c = Connectivity();
    bool online(List<ConnectivityResult> r) =>
        r.any((x) => x != ConnectivityResult.none);
    yield online(await c.checkConnectivity());
    yield* c.onConnectivityChanged.map(online);
  },
);
