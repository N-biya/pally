import 'dart:io';

import 'package:drift/drift.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/mappers/payment_messaging_mappers.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/core/sync/sync_remote.dart';

/// Payment proof images during sync (SYNC-04, ARCH §7 step 6, SEC §4).
///
/// - A live payment whose proof is still a file on this phone: upload it
///   to `payment-proofs/{business_id}/{payment_id}.jpg`, point the payment
///   at that key (queued for push), then delete the local file.
/// - A deleted payment: its uploaded image is deleted too (SEC §9), and a
///   local file is removed.
///
/// Stops at the first transient failure; the rest wait for the next sync.
class ProofSync {
  ProofSync({required this.db, required SyncRemote remote}) : _remote = remote;

  final AppDatabase db;
  final SyncRemote _remote;

  /// Whether every pending proof was handled.
  Future<bool> run() async {
    final rows =
        await (db.select(db.payments)
              ..where((p) => p.proofPath.isNotNull())
              ..orderBy([(p) => OrderingTerm.asc(p.createdAt)]))
            .get();
    for (final row in rows) {
      final p = row.toDomain();
      final repo = PaymentRepository(db, businessId: p.businessId);
      final path = p.proofPath!;
      try {
        if (p.deletedAt != null) {
          if (isLocalProofPath(path)) {
            await _deleteFile(path);
          } else {
            await _remote.deleteProof(path);
          }
          await repo.upsert(p.copyWith(proofPath: null));
          continue;
        }
        if (!isLocalProofPath(path)) continue;
        final file = File(path);
        if (!file.existsSync()) {
          // Lost (e.g. app data cleared): nothing to upload.
          await repo.upsert(p.copyWith(proofPath: null));
          continue;
        }
        final key = '${p.businessId}/${p.id}.jpg';
        await _remote.uploadProof(key, await file.readAsBytes());
        await repo.upsert(p.copyWith(proofPath: key));
        await _deleteFile(path);
      } on SyncFailure catch (f) {
        if (f.kind == SyncFailureKind.rejected) continue; // try the next
        return false;
      }
    }
    return true;
  }

  static Future<void> _deleteFile(String path) async {
    final f = File(path);
    if (f.existsSync()) await f.delete();
  }
}
