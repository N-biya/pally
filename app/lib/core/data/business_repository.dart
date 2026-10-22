import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/full_row.dart';
import 'package:parchi/core/db/mappers/business_mappers.dart';
import 'package:parchi/core/db/outbox_dao.dart';
import 'package:parchi/core/models/business.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Finds the signed-in user's business: the local DB first (offline-first),
/// then the server (fresh install / new phone), caching what it finds.
/// RLS only returns businesses the user is a member of.
class BusinessRepository {
  BusinessRepository(
    this._db, {
    Future<Map<String, Object?>?> Function()? fetchRemote,
  }) : _fetchRemote = fetchRemote;

  final AppDatabase _db;
  final Future<Map<String, Object?>?> Function()? _fetchRemote;

  Future<Business?> local() async {
    final row =
        await (_db.select(_db.businesses)
              ..where((b) => b.deletedAt.isNull())
              ..limit(1))
            .getSingleOrNull();
    return row?.toDomain();
  }

  Stream<Business?> watch(String id) =>
      (_db.select(_db.businesses)..where((b) => b.id.equals(id)))
          .watchSingleOrNull()
          .map((r) => r?.toDomain());

  /// Local business, else the server's (saved locally without an outbox
  /// entry: it came from the server). Null when the user has none yet.
  Future<Business?> resolve() async {
    final found = await local();
    if (found != null) return found;
    final json = await _fetchRemote?.call();
    if (json == null) return null;
    final remote = businessFromWire(json);
    await saveFromServer(remote);
    return remote;
  }

  /// Stores a server-authoritative row (RPC result or pull).
  /// Seller edits (SET-01/02): the row and its outbox entry in one
  /// transaction. Returns the stamped business.
  Future<Business> update(Business business) => _db.transaction(() async {
    final stamped = business.copyWith(updatedAt: DateTime.now().toUtc());
    await _db
        .into(_db.businesses)
        .insertOnConflictUpdate(fullRow(stamped.toRow()));
    await OutboxDao(_db).add(
      table: 'businesses',
      rowId: stamped.id,
      op: OutboxOp.upsert,
      payload: stamped.toWire(),
      now: stamped.updatedAt,
    );
    return stamped;
  });

  /// Merges [changes] into `settings` and saves.
  Future<Business> updateSettings(
    Business business,
    Map<String, Object?> changes,
  ) => update(business.copyWith(settings: {...business.settings, ...changes}));

  Future<void> saveFromServer(Business business) => _db
      .into(_db.businesses)
      .insertOnConflictUpdate(fullRow(business.toRow()));
}

final businessRepositoryProvider = Provider<BusinessRepository>(
  (ref) => BusinessRepository(
    ref.watch(appDatabaseProvider),
    fetchRemote: () => Supabase.instance.client
        .from('businesses')
        .select()
        .isFilter('deleted_at', null)
        .limit(1)
        .maybeSingle(),
  ),
);

/// The active business, live (default delivery charge, presets…).
final currentBusinessProvider = StreamProvider<Business?>((ref) {
  final id = ref.watch(currentBusinessIdProvider);
  return id == null
      ? Stream.value(null)
      : ref.watch(businessRepositoryProvider).watch(id);
});
