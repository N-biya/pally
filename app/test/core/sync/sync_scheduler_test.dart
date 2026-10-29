import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/mappers/customer_mappers.dart';
import 'package:parchi/core/db/outbox_dao.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:parchi/core/sync/sync_controller.dart';
import 'package:parchi/core/sync/sync_remote.dart';
import 'package:parchi/core/sync/sync_scheduler.dart';
import 'package:parchi/core/sync/sync_status.dart';
import 'package:parchi/core/widgets/sync_dot.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/fake_sync_remote.dart';
import '../../helpers/sample_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('scheduler triggers', () {
    late int syncs;
    late StreamController<bool> online;
    late StreamController<int> pending;
    late int registered;

    SyncScheduler start() => SyncScheduler(
      sync: () async => syncs++,
      online: online.stream,
      pending: pending.stream,
      registerPeriodic: () async => registered++,
    );

    setUp(() {
      syncs = 0;
      registered = 0;
      online = StreamController<bool>.broadcast(sync: true);
      pending = StreamController<int>.broadcast(sync: true);
    });

    test('syncs at once and registers the 15-minute task', () {
      final s = start();
      addTearDown(s.dispose);
      expect(syncs, 1);
      expect(registered, 1);
    });

    test('polls for order requests at once and every 2 minutes', () {
      fakeAsync((async) {
        var polls = 0;
        final s = SyncScheduler(
          sync: () async => syncs++,
          online: online.stream,
          pending: pending.stream,
          poll: () async => polls++,
        );
        expect(polls, 1);
        async.elapse(const Duration(minutes: 4));
        expect(polls, 3);
        s.dispose();
        async.elapse(const Duration(minutes: 4));
        expect(polls, 3);
      });
    });

    test('back online syncs; staying online does not', () {
      final s = start();
      addTearDown(s.dispose);
      online
        ..add(true)
        ..add(true);
      expect(syncs, 1);
      online
        ..add(false)
        ..add(true);
      expect(syncs, 2);
    });

    testWidgets('writes sync 3 s after the last one (debounced)', (
      tester,
    ) async {
      final s = start();
      addTearDown(s.dispose);
      pending
        ..add(0)
        ..add(1);
      await tester.pump(const Duration(seconds: 2));
      pending.add(2);
      await tester.pump(const Duration(seconds: 2));
      expect(syncs, 1); // only the start-up sync so far
      await tester.pump(const Duration(seconds: 2));
      expect(syncs, 2);
      // The outbox draining (count going down) is not a write.
      pending.add(0);
      await tester.pump(const Duration(seconds: 5));
      expect(syncs, 2);
    });

    testWidgets('resuming the app syncs', (tester) async {
      final s = start();
      addTearDown(s.dispose);
      const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      expect(syncs, 2);
    });
  });

  group('controller and status', () {
    late FakeSyncRemote remote;
    late ProviderContainer c;

    Future<ProviderContainer> container({
      AppStart start = AppStart.ready,
    }) async {
      SharedPreferences.setMockInitialValues({});
      final db = inMemoryDatabase();
      addTearDown(db.close);
      remote = FakeSyncRemote();
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(
            await SharedPreferences.getInstance(),
          ),
          appDatabaseProvider.overrideWith(() => DatabaseController(db)),
          syncRemoteProvider.overrideWithValue(remote),
          appStartProvider.overrideWith(() => FixedAppStart(start)),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    Future<void> addEntry(String id) =>
        OutboxDao(
          c.read(appDatabaseProvider),
        ).add(
          table: 'customers',
          rowId: id,
          op: OutboxOp.upsert,
          payload: fullCustomer()
              .copyWith(id: id, phone: null, deletedAt: null)
              .toWire(),
          now: DateTime.utc(2026, 10, 20),
        );

    test('one run at a time; success remembers the time', () async {
      c = await container();
      await addEntry('c1');
      final ctl = c.read(syncControllerProvider.notifier);
      final a = ctl.sync();
      final b = ctl.sync();
      expect(c.read(syncControllerProvider).running, isTrue);
      await Future.wait([a, b]);
      expect(remote.calls, ['customers:c1']); // pushed once
      final run = c.read(syncControllerProvider);
      expect(run.running, isFalse);
      expect(run.lastFailed, isFalse);
      expect(run.lastSyncedAt, isNotNull);
      expect(
        c
            .read(sharedPreferencesProvider)
            .getString(SyncController.lastSyncedKey),
        isNotNull,
      );
    });

    test('offline: failed run keeps the old time', () async {
      c = await container();
      await addEntry('c1');
      remote.failures.add(
        const SyncFailure(SyncFailureKind.transient, 'network'),
      );
      await c.read(syncControllerProvider.notifier).sync();
      final run = c.read(syncControllerProvider);
      expect(run.lastFailed, isTrue);
      expect(run.lastSyncedAt, isNull);
    });

    test('signed out: no sync', () async {
      c = await container(start: AppStart.signedOut);
      await addEntry('c1');
      await c.read(syncControllerProvider.notifier).sync();
      expect(remote.calls, isEmpty);
    });

    test('SyncDot state: pending, failed, synced', () async {
      c = await container();
      final sub = c.listen(outboxCountsProvider, (_, _) {});
      addTearDown(sub.close);
      await addEntry('c1');
      await c.read(outboxCountsProvider.future);
      await pumpEventQueue();
      expect(c.read(syncStateProvider), isA<SyncPending>());

      remote.rejectIds.add('c1');
      await c.read(syncControllerProvider.notifier).sync();
      await pumpEventQueue();
      expect(c.read(syncStateProvider), isA<SyncFailed>());

      final dao = OutboxDao(c.read(appDatabaseProvider));
      remote.rejectIds.clear();
      await dao.retry((await dao.watchFailed().first).map((e) => e.id));
      await c.read(syncControllerProvider.notifier).sync();
      await pumpEventQueue();
      expect(c.read(syncStateProvider), isA<Synced>());
    });
  });
}
