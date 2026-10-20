import 'dart:convert';

import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/mappers/wire_base.dart';
import 'package:parchi/core/db/outbox_dao.dart';
import 'package:parchi/core/sync/sync_remote.dart';

/// Retry waits after the 1st, 2nd… transient failure (ARCH §5).
const pushBackoff = [
  Duration(seconds: 5),
  Duration(seconds: 30),
  Duration(minutes: 2),
  Duration(minutes: 10),
  Duration(hours: 1),
];

/// Most rows per upsert call.
const pushBatchSize = 100;

/// What one push did.
typedef PushReport = ({int pushed, int rejected, bool complete});

/// Drains the outbox to the server (SYNC-01, ARCH §5 Push).
///
/// Entries go strictly in creation order, as runs of the same table of at
/// most [pushBatchSize] rows (several edits of one row send only the
/// latest). Push stops at the first entry still backing off or failing
/// transiently, because later rows may depend on it (an order before its
/// items). A batch the server rejects is retried row by row so only the
/// bad rows are parked as failed. An expired session is refreshed once.
class PushEngine {
  PushEngine({
    required AppDatabase db,
    required SyncRemote remote,
    DateTime Function()? clock,
  }) : _outbox = OutboxDao(db),
       _remote = remote,
       _clock = clock ?? DateTime.now;

  final OutboxDao _outbox;
  final SyncRemote _remote;
  final DateTime Function() _clock;

  Future<PushReport> push() async {
    var pushed = 0;
    var rejected = 0;
    var refreshed = false;
    while (true) {
      final entries = await _outbox.pushable();
      if (entries.isEmpty) {
        return (pushed: pushed, rejected: rejected, complete: true);
      }
      final now = _clock().toUtc();
      final run = _nextRun(entries);
      if (run.first.nextAttemptAt case final next? when next.isAfter(now)) {
        return (pushed: pushed, rejected: rejected, complete: false);
      }
      try {
        await _send(run);
        await _outbox.remove(run.map((e) => e.id));
        pushed += run.length;
      } on SyncFailure catch (f) {
        switch (f.kind) {
          case SyncFailureKind.auth when !refreshed:
            refreshed = true;
            try {
              await _remote.refreshSession();
            } on SyncFailure {
              await _backOff(run, f);
              return (pushed: pushed, rejected: rejected, complete: false);
            }
          case SyncFailureKind.rejected:
            final r = await _isolate(run);
            pushed += r.pushed;
            rejected += r.rejected;
            if (!r.complete) {
              return (pushed: pushed, rejected: rejected, complete: false);
            }
          case SyncFailureKind.transient || SyncFailureKind.auth:
            await _backOff(run, f);
            return (pushed: pushed, rejected: rejected, complete: false);
        }
      }
    }
  }

  /// The leading run of same-table entries, capped at [pushBatchSize].
  List<OutboxEntry> _nextRun(List<OutboxEntry> entries) {
    final table = entries.first.targetTable;
    return [
      for (final e in entries.takeWhile((e) => e.targetTable == table)) e,
    ].take(pushBatchSize).toList();
  }

  /// Upserts the latest payload per row, keeping first-seen row order.
  Future<void> _send(List<OutboxEntry> run) {
    final latest = <String, WireRow>{};
    for (final e in run) {
      latest
        ..remove(e.rowId)
        ..[e.rowId] = (jsonDecode(e.payloadJson) as Map)
            .cast<String, Object?>();
    }
    return _remote.upsert(run.first.targetTable, latest.values.toList());
  }

  /// One row at a time, so a rejected batch parks only the bad rows.
  Future<PushReport> _isolate(List<OutboxEntry> run) async {
    var pushed = 0;
    var rejected = 0;
    final byRow = <String, List<OutboxEntry>>{};
    for (final e in run) {
      (byRow[e.rowId] ??= []).add(e);
    }
    for (final group in byRow.values) {
      try {
        await _send(group);
        await _outbox.remove(group.map((e) => e.id));
        pushed += group.length;
      } on SyncFailure catch (f) {
        if (f.kind != SyncFailureKind.rejected) {
          await _backOff(group, f);
          return (pushed: pushed, rejected: rejected, complete: false);
        }
        await _outbox.markFailed(group.map((e) => e.id), f.code);
        rejected += group.length;
      }
    }
    return (pushed: pushed, rejected: rejected, complete: true);
  }

  Future<void> _backOff(List<OutboxEntry> run, SyncFailure f) {
    final attempt = run.first.attempts;
    final wait = pushBackoff[attempt.clamp(0, pushBackoff.length - 1)];
    return _outbox.backOff(
      run,
      next: _clock().toUtc().add(wait),
      error: f.code,
    );
  }
}
