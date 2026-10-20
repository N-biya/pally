import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/sync/sync_controller.dart';
import 'package:parchi/core/widgets/sync_dot.dart';

/// What the app bar's SyncDot shows (SYNC-03): a run in progress, rejected
/// changes, changes waiting, or all synced.
final syncStateProvider = Provider<SyncState>((ref) {
  if (ref.watch(syncControllerProvider).running) return const Syncing();
  final counts = ref.watch(outboxCountsProvider).value;
  if (counts == null) return const Synced();
  if (counts.failed > 0) return const SyncFailed();
  if (counts.pending > 0) return SyncPending(counts.pending);
  return const Synced();
});

/// Pull-to-refresh and "Sync now".
final syncNowProvider = Provider<Future<void> Function()>(
  (ref) => ref.read(syncControllerProvider.notifier).sync,
);
