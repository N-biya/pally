import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/widgets/sync_dot.dart';

/// What the app bar's SyncDot shows: changes waiting in the outbox.
/// SYNC-03 adds the syncing and failed states.
final syncStateProvider = StreamProvider<SyncState>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final count = db.outbox.id.count();
  return (db.selectOnly(db.outbox)..addColumns([count])).watchSingle().map((r) {
    final n = r.read(count) ?? 0;
    return n == 0 ? const Synced() : SyncPending(n);
  });
});

/// Pull-to-refresh ("sync now"). A no-op until the sync engine lands
/// (SYNC-01…03); screens already call it.
final syncNowProvider = Provider<Future<void> Function()>(
  (ref) => () async {},
);
