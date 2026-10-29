import 'dart:typed_data';

import 'package:parchi/core/db/mappers/wire_base.dart';
import 'package:parchi/core/sync/sync_remote.dart';

/// An in-memory Supabase for sync tests: per-table rows, `lww_guard` on
/// upsert, a server clock stamping `server_updated_at`, and failures on cue.
class FakeSyncRemote implements SyncRemote {
  FakeSyncRemote({DateTime? start})
    : _clock = start ?? DateTime.utc(2026, 10, 20, 12);

  final rows = <String, Map<String, WireRow>>{};
  final calls = <String>[];

  /// Next upsert outcomes (null = succeed); consumed in order.
  final failures = <SyncFailure?>[];

  /// Row ids the server always rejects.
  final rejectIds = <String>{};
  int refreshes = 0;
  bool refreshFails = false;
  DateTime _clock;

  DateTime _tick() => _clock = _clock.add(const Duration(milliseconds: 1));

  /// Puts a row on the server as if another device had pushed it.
  void seed(String table, WireRow row) {
    (rows[table] ??= {})[row['id']! as String] = {
      ...row,
      'server_updated_at': _tick().toIso8601String(),
    };
  }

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
      // lww_guard: older writes are ignored (and don't bump the cursor).
      if (old != null &&
          DateTime.parse(
            r['updated_at']! as String,
          ).isBefore(DateTime.parse(old['updated_at']! as String))) {
        continue;
      }
      seed(table, r);
    }
  }

  @override
  Future<List<WireRow>> changedSince(
    String table, {
    required DateTime? since,
    required int limit,
  }) async {
    DateTime at(WireRow r) => DateTime.parse(r['server_updated_at']! as String);
    final all =
        (rows[table]?.values ?? const <WireRow>[])
            .where((r) => since == null || !at(r).isBefore(since))
            .toList()
          ..sort((a, b) => at(a).compareTo(at(b)));
    return all.take(limit).toList();
  }

  /// Storage: uploaded proofs by key.
  final proofs = <String, Uint8List>{};
  final deletedProofs = <String>[];

  /// Next proof upload fails with this, once.
  SyncFailure? proofFailure;

  @override
  Future<void> uploadProof(String key, Uint8List jpeg) async {
    if (proofFailure case final f?) {
      proofFailure = null;
      throw f;
    }
    proofs[key] = jpeg;
  }

  final productImages = <String, Uint8List>{};

  @override
  Future<void> uploadProductImage(String key, Uint8List jpeg) async {
    productImages[key] = jpeg;
  }

  @override
  Future<void> deleteProof(String key) async {
    deletedProofs.add(key);
    proofs.remove(key);
  }

  @override
  Future<String> proofUrl(String key) async => 'https://signed.example/$key';

  @override
  Future<void> refreshSession() async {
    refreshes++;
    if (refreshFails) {
      throw const SyncFailure(SyncFailureKind.auth, '401');
    }
  }
}
