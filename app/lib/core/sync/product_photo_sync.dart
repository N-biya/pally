import 'dart:io';

import 'package:drift/drift.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/mappers/catalog_mappers.dart';
import 'package:parchi/core/sync/sync_remote.dart';
import 'package:parchi/features/catalog/data/product_repository.dart';

/// Order-page pictures during sync: a public product with a photo on this
/// phone that the server doesn't have yet is uploaded to
/// `product-images/{business_id}/{product_id}.jpg` and the product points
/// at that key (queued for push). Covers photos added offline, before the
/// order page existed, or when the editor's upload failed.
///
/// Private products are never uploaded: the bucket is public.
class ProductPhotoSync {
  ProductPhotoSync({required this.db, required SyncRemote remote})
    : _remote = remote;

  final AppDatabase db;
  final SyncRemote _remote;

  /// Whether every waiting picture was handled.
  Future<bool> run() async {
    final rows =
        await (db.select(db.products)..where(
              (p) =>
                  p.imagePath.isNotNull() &
                  p.publicImagePath.isNull() &
                  p.isPublic.equals(true) &
                  p.deletedAt.isNull(),
            ))
            .get();
    for (final row in rows) {
      final p = row.toDomain();
      final file = File(p.imagePath!);
      if (!file.existsSync()) continue;
      final key = '${p.businessId}/${p.id}.jpg';
      try {
        await _remote.uploadProductImage(key, await file.readAsBytes());
      } on SyncFailure catch (f) {
        if (f.kind == SyncFailureKind.rejected) continue;
        return false;
      }
      await ProductRepository(
        db,
        businessId: p.businessId,
      ).upsert(p.copyWith(publicImagePath: key));
    }
    return true;
  }
}
