import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/wire_base.dart';
import 'package:parchi/core/db/outbox_dao.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/sync/push_engine.dart';
import 'package:parchi/core/sync/sync_remote.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// A server that stores rows per table and fails on cue.
class FakeRemote implements SyncRemote {
  final rows = <String, Map<String, WireRow>>{};
  final calls = <String>[];

  /// Next upsert outcomes (null = succeed); consumed in order.
  final failures = <SyncFailure?>[];

  /// Row ids the server always rejects.
  final rejectIds = <String>{};
  int refreshes = 0;
  bool refreshFails = false;

  @override
  Future<void> upsert(String table, List<WireRow> batch) async {
    calls.add('$table:${batch.map((r) => r['id']).join(',')}');
    if (failures.isNotEmpty) {
      final f = failures.removeAt(0);
      if (f != null) throw f;
    }
    if (batch.any((r) => rejectIds.contains(r['id']))) {
      throw const SyncFailure(SyncFailureKind.rejected, '23503');
    }
    final t = rows[table] ??= {};
    for (final r in batch) {
      final old = t[r['id']! as String];
      // lww_guard: older writes are ignored.
      if (old == null ||
          (r['updated_at']! as String).compareTo(
                old['updated_at']! as String,
              ) >=
              0) {
        t[r['id']! as String] = r;
      }
    }
  }

  @override
  Future<List<WireRow>> changedSince(
    String table, {
    required DateTime? since,
    required int limit,
  }) async => const [];

  @override
  Future<void> refreshSession() async {
    refreshes++;
    if (refreshFails) {
      throw const SyncFailure(SyncFailureKind.auth, '401');
    }
  }
}

void main() {
  late AppDatabase db;
  late OutboxDao outbox;
  late FakeRemote remote;
  late DateTime now;
  late PushEngine engine;

  setUp(() {
    db = inMemoryDatabase();
    outbox = OutboxDao(db);
    remote = FakeRemote();
    now = DateTime.utc(2026, 10, 20, 9);
    engine = PushEngine(db: db, remote: remote, clock: () => now);
  });
  tearDown(() => db.close());

  Future<void> add(String table, String id, {String at = '08:00:00'}) =>
      outbox.add(
        table: table,
        rowId: id,
        op: OutboxOp.upsert,
        payload: {
          'id': id,
          'total': 12.5,
          'updated_at': '2026-10-20T${at}Z',
        },
        now: now,
      );

  test('pushes in order as same-table runs, then empties the outbox', () async {
    await add('customers', 'c1');
    await add('orders', 'o1');
    await add('order_items', 'i1');
    await add('order_items', 'i2');
    await add('orders', 'o2');
    final r = await engine.push();
    expect(r, (pushed: 5, rejected: 0, complete: true));
    expect(remote.calls, [
      'customers:c1',
      'orders:o1',
      'order_items:i1,i2',
      'orders:o2',
    ]);
    // Paisa were converted when the entry was written; sent as is.
    expect(remote.rows['orders']!['o1']!['total'], 12.5);
    expect(await outbox.pending(), isEmpty);
  });

  test('several edits of one row send only the latest', () async {
    await add('orders', 'o1', at: '09:00:00');
    await add('orders', 'o1', at: '09:05:00');
    await engine.push();
    expect(remote.calls, ['orders:o1']);
    expect(remote.rows['orders']!['o1']!['updated_at'], '2026-10-20T09:05:00Z');
  });

  test('batches are capped at 100 rows', () async {
    for (var i = 0; i < 150; i++) {
      await add('products', 'p$i');
    }
    await engine.push();
    expect(remote.calls, hasLength(2));
    expect(remote.calls.first.split(',').length, 100);
  });

  test('re-pushing is safe: the newer row stays', () async {
    await add('orders', 'o1', at: '09:05:00');
    await engine.push();
    await add('orders', 'o1', at: '09:00:00'); // stale replay
    await engine.push();
    expect(remote.rows['orders']!['o1']!['updated_at'], '2026-10-20T09:05:00Z');
  });

  test(
    'transient failure backs off 5 s, 30 s… and blocks later rows',
    () async {
      await add('orders', 'o1');
      await add('order_items', 'i1');
      remote.failures.add(const SyncFailure(SyncFailureKind.transient, '503'));
      var r = await engine.push();
      expect(r.complete, isFalse);
      expect(remote.calls, ['orders:o1']); // items wait for their order
      var e = (await outbox.pending()).first;
      expect(e.attempts, 1);
      expect(e.lastError, '503');
      expect(e.nextAttemptAt, now.add(const Duration(seconds: 5)));

      // Too early: nothing is sent.
      r = await engine.push();
      expect(remote.calls, hasLength(1));

      now = now.add(const Duration(seconds: 6));
      remote.failures.add(
        const SyncFailure(SyncFailureKind.transient, 'network'),
      );
      await engine.push();
      e = (await outbox.pending()).first;
      expect(e.attempts, 2);
      expect(e.nextAttemptAt, now.add(const Duration(seconds: 30)));

      now = now.add(const Duration(minutes: 1));
      r = await engine.push();
      expect(r, (pushed: 2, rejected: 0, complete: true));
    },
  );

  test('a rejected row is parked as failed; the rest still go', () async {
    await add('customers', 'c1');
    await add('customers', 'bad');
    await add('customers', 'c3');
    remote.rejectIds.add('bad');
    final r = await engine.push();
    expect(r, (pushed: 2, rejected: 1, complete: true));
    expect(remote.rows['customers']!.keys, {'c1', 'c3'});
    final failed = await outbox.watchFailed().first;
    expect(failed.single.rowId, 'bad');
    expect(failed.single.lastError, '23503');

    // Later pushes skip it; a manual retry sends it again.
    remote.rejectIds.clear();
    await outbox.retry([failed.single.id]);
    expect((await engine.push()).pushed, 1);
    expect(remote.rows['customers']!.keys, contains('bad'));
  });

  test('401 refreshes the session once and retries', () async {
    await add('orders', 'o1');
    remote.failures.add(const SyncFailure(SyncFailureKind.auth, 'PGRST301'));
    final r = await engine.push();
    expect(r.complete, isTrue);
    expect(remote.refreshes, 1);
    expect(remote.calls, ['orders:o1', 'orders:o1']);
  });

  test('refresh failing backs off instead of looping', () async {
    await add('orders', 'o1');
    remote
      ..refreshFails = true
      ..failures.add(const SyncFailure(SyncFailureKind.auth, '401'));
    final r = await engine.push();
    expect(r.complete, isFalse);
    expect((await outbox.pending()).single.attempts, 1);
  });

  test('errors are sorted without keeping server messages', () {
    SyncFailure c(Object e) => classifySyncError(e);
    expect(
      c(const PostgrestException(message: 'x', code: '23505')).kind,
      SyncFailureKind.rejected,
    );
    expect(
      c(const PostgrestException(message: 'x', code: '42501')).kind,
      SyncFailureKind.rejected,
    );
    expect(
      c(const PostgrestException(message: 'x', code: 'PGRST301')).kind,
      SyncFailureKind.auth,
    );
    expect(
      c(const PostgrestException(message: 'x', code: '503')).kind,
      SyncFailureKind.transient,
    );
    expect(
      c(const PostgrestException(message: 'x', code: '08006')).kind,
      SyncFailureKind.transient,
    );
    final f = c(
      const PostgrestException(
        message: 'duplicate key (phone)=(03001234567)',
        code: '23505',
      ),
    );
    expect(f.toString(), isNot(contains('0300')));
  });
}
