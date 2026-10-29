import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:parchi/core/sync/sync_controller.dart';
import 'package:parchi/features/requests/data/order_requests.dart';
import 'package:parchi/features/requests/data/request_notifier.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';

/// WorkManager task name for the periodic background sync.
const syncTask = 'parchi.sync';

/// Debounce after local writes (ARCH §5 Triggers).
const syncDebounce = Duration(seconds: 3);

/// How often the open app looks for new order-page requests.
const requestPollEvery = Duration(minutes: 2);

/// Starts syncs (SYNC-03, ARCH §5 Triggers): at once (app start after
/// auth), on resume, when the network comes back, [syncDebounce] after
/// the outbox grows, and registers the 15-minute background task. While
/// the app is open, `poll` (new order requests) runs at start, on resume
/// and every `pollEvery`, since phones like Xiaomi often hold back the
/// background task.
class SyncScheduler {
  SyncScheduler({
    required Future<void> Function() sync,
    required Stream<bool> online,
    required Stream<int> pending,
    Future<void> Function()? registerPeriodic,
    Future<void> Function()? poll,
    Duration debounce = syncDebounce,
    Duration pollEvery = requestPollEvery,
  }) : _sync = sync,
       _debounce = debounce {
    unawaited(_sync());
    if (poll != null) {
      unawaited(poll());
      _poll = Timer.periodic(pollEvery, (_) => unawaited(poll()));
    }
    _lifecycle = AppLifecycleListener(
      onResume: () {
        unawaited(_sync());
        if (poll != null) unawaited(poll());
      },
    );
    bool? wasOnline;
    _subs
      ..add(
        online.listen((now) {
          if (now && wasOnline == false) unawaited(_sync());
          wasOnline = now;
        }),
      )
      ..add(
        pending.listen((n) {
          if (n > (_lastPending ?? n)) _schedule();
          _lastPending = n;
        }),
      );
    if (registerPeriodic != null) unawaited(registerPeriodic());
  }

  final Future<void> Function() _sync;
  final Duration _debounce;
  late final AppLifecycleListener _lifecycle;
  final _subs = <StreamSubscription<Object?>>[];
  Timer? _timer;
  Timer? _poll;
  int? _lastPending;

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(_debounce, () => unawaited(_sync()));
  }

  void dispose() {
    _timer?.cancel();
    _poll?.cancel();
    _lifecycle.dispose();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
  }
}

Future<void> registerPeriodicSync() => Workmanager().registerPeriodicTask(
  syncTask,
  syncTask,
  frequency: const Duration(minutes: 15),
  constraints: Constraints(networkType: NetworkType.connected),
  existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
);

/// Lives while signed in with a business; watched by the app root.
final syncSchedulerProvider = Provider<SyncScheduler?>((ref) {
  if (ref.watch(appStartProvider) != AppStart.ready) return null;
  final controller = ref.read(syncControllerProvider.notifier);
  final online = StreamController<bool>();
  final pending = StreamController<int>();
  ref
    ..listen(onlineProvider, (_, next) {
      if (next.value case final v?) online.add(v);
    }, fireImmediately: true)
    ..listen(outboxCountsProvider, (_, next) {
      if (next.value case final v?) pending.add(v.pending);
    }, fireImmediately: true);
  final scheduler = SyncScheduler(
    sync: controller.sync,
    online: online.stream,
    pending: pending.stream,
    registerPeriodic: registerPeriodicSync,
    poll: () async {
      await notifyNewRequests(
        Supabase.instance.client,
        ref.read(sharedPreferencesProvider),
      );
      ref.invalidate(pendingRequestsProvider);
    },
  );
  ref.onDispose(() {
    scheduler.dispose();
    unawaited(online.close());
    unawaited(pending.close());
  });
  return scheduler;
});
