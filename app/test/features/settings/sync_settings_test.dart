import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/sync/sync_controller.dart';
import 'package:parchi/core/sync/sync_status.dart';
import 'package:parchi/features/settings/presentation/sync_settings_screen.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';

class _FixedRun extends SyncController {
  _FixedRun(this.run);
  final SyncRun run;
  @override
  SyncRun build() => run;
}

OutboxEntry entry(int id, String table) => OutboxEntry(
  id: id,
  targetTable: table,
  rowId: 'r$id',
  op: OutboxOp.upsert,
  payloadJson: '{}',
  attempts: 0,
  lastError: '23503',
  failed: true,
  createdAt: DateTime.now().toUtc(),
);

void main() {
  late AppDatabase db;
  late int syncs;

  Future<void> pump(
    WidgetTester tester, {
    SyncRun run = (running: false, lastSyncedAt: null, lastFailed: false),
    ({int pending, int failed}) counts = (pending: 0, failed: 0),
    List<OutboxEntry> failed = const [],
    bool settle = true,
  }) async {
    db = inMemoryDatabase();
    addTearDown(db.close);
    syncs = 0;
    await pumpRouted(
      tester,
      const SyncSettingsScreen(),
      overrides: [
        ...await appOverrides(),
        appDatabaseProvider.overrideWith(() => DatabaseController(db)),
        syncControllerProvider.overrideWith(() => _FixedRun(run)),
        outboxCountsProvider.overrideWith((ref) => Stream.value(counts)),
        failedSyncEntriesProvider.overrideWith((ref) => Stream.value(failed)),
        syncNowProvider.overrideWithValue(() async => syncs++),
      ],
      settle: settle,
    );
  }

  testWidgets('never synced, nothing waiting, sync now', (tester) async {
    await pump(tester);
    expect(find.text('Not synced yet'), findsOneWidget);
    expect(find.text('Everything is backed up'), findsOneWidget);
    await tester.tap(find.text('Sync now'));
    await tester.pump();
    expect(syncs, 1);
  });

  testWidgets('last synced, pending changes and an offline failure', (
    tester,
  ) async {
    await pump(
      tester,
      run: (
        running: false,
        lastSyncedAt: DateTime.now().toUtc(),
        lastFailed: true,
      ),
      counts: (pending: 3, failed: 0),
    );
    expect(find.textContaining('Last synced Today'), findsOneWidget);
    expect(find.text('3 changes waiting to save'), findsOneWidget);
    expect(find.textContaining("Couldn't reach the server"), findsOneWidget);
  });

  testWidgets('while running the button waits', (tester) async {
    await pump(
      tester,
      run: (running: true, lastSyncedAt: null, lastFailed: false),
      settle: false,
    );
    expect(find.text('Syncing…'), findsOneWidget);
    await tester.tap(find.text('Syncing…'));
    expect(syncs, 0);
  });

  testWidgets('rejected changes are listed with retry', (tester) async {
    await pump(
      tester,
      counts: (pending: 0, failed: 2),
      failed: [entry(1, 'orders'), entry(2, 'customers')],
    );
    expect(find.text("2 changes couldn't sync"), findsOneWidget);
    expect(find.text('Order'), findsOneWidget);
    expect(find.text('Customer'), findsOneWidget);
    expect(find.textContaining('Error 23503'), findsNWidgets(2));
    await tester.runAsync(() async {
      await tester.tap(find.text('Retry').first);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(syncs, 1);
  });

  testWidgets('duplicate transaction ID: explained, no retry (PSEC-01)', (
    tester,
  ) async {
    await pump(
      tester,
      counts: (pending: 0, failed: 1),
      failed: [entry(1, 'payments').copyWith(lastError: const Value('23505'))],
    );
    expect(
      find.textContaining('Transaction ID already used on another payment'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('renders in Urdu', (tester) async {
    await pumpRouted(
      tester,
      const SyncSettingsScreen(),
      locale: const Locale('ur'),
      overrides: [
        ...await appOverrides(),
        syncControllerProvider.overrideWith(
          () => _FixedRun((
            running: false,
            lastSyncedAt: null,
            lastFailed: false,
          )),
        ),
        outboxCountsProvider.overrideWith(
          (ref) => Stream.value((pending: 1, failed: 0)),
        ),
        failedSyncEntriesProvider.overrideWith(
          (ref) => Stream.value(const <OutboxEntry>[]),
        ),
      ],
    );
    expect(find.text('سنک'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
