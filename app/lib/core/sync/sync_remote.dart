import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:http/http.dart' as http;
import 'package:parchi/core/db/mappers/wire_base.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// How a failed remote call should be handled (ARCH §5).
enum SyncFailureKind {
  /// Offline, timeout, 5xx, 408, 429: back off and try again.
  transient,

  /// Session expired: refresh, then try again.
  auth,

  /// The server refused the data (constraint, RLS, bad value): retrying
  /// won't help; surface it in Settings → Sync.
  rejected,
}

/// A failed remote call. [code] is a Postgres/PostgREST code or HTTP
/// status — never the server's message, which can quote row values
/// (phone numbers, addresses).
class SyncFailure implements Exception {
  const SyncFailure(this.kind, this.code);

  final SyncFailureKind kind;
  final String code;

  @override
  String toString() => 'SyncFailure(${kind.name}, $code)';
}

/// What the sync engine needs from the server (fake in tests).
abstract interface class SyncRemote {
  /// PostgREST upsert on `id`; the server's `lww_guard` keeps the newer
  /// row, so re-sending is safe. Throws [SyncFailure].
  Future<void> upsert(String table, List<WireRow> rows);

  /// Rows changed at or after [since] by `server_updated_at`, oldest
  /// first. Throws [SyncFailure].
  Future<List<WireRow>> changedSince(
    String table, {
    required DateTime? since,
    required int limit,
  });

  /// Refreshes the auth session; throws [SyncFailure] if that fails.
  Future<void> refreshSession();

  /// Uploads a payment proof JPEG to `payment-proofs/[key]` (replacing).
  Future<void> uploadProof(String key, Uint8List jpeg);

  /// Deletes a payment proof (its payment was deleted, SEC §9).
  Future<void> deleteProof(String key);

  /// A short-lived link for viewing a proof on another phone.
  Future<String> proofUrl(String key);

  /// Uploads a public product picture for the order page.
  Future<void> uploadProductImage(String key, Uint8List jpeg);
}

/// Sorts any error from a remote call into a [SyncFailure].
SyncFailure classifySyncError(Object e) {
  if (e is SyncFailure) return e;
  if (e is SocketException ||
      e is TimeoutException ||
      e is HandshakeException ||
      e is http.ClientException) {
    return const SyncFailure(SyncFailureKind.transient, 'network');
  }
  if (e is AuthException) {
    return SyncFailure(SyncFailureKind.auth, e.statusCode ?? 'auth');
  }
  if (e is PostgrestException) {
    final code = e.code ?? 'unknown';
    if (const {'401', 'PGRST301', 'PGRST302', 'PGRST303'}.contains(code)) {
      return SyncFailure(SyncFailureKind.auth, code);
    }
    // A 3-digit code is an HTTP status; 5-character ones are SQLSTATE.
    final status = code.length == 3 ? int.tryParse(code) : null;
    if (status != null) {
      final transient = status >= 500 || status == 408 || status == 429;
      return SyncFailure(
        transient ? SyncFailureKind.transient : SyncFailureKind.rejected,
        code,
      );
    }
    // SQLSTATE classes that are about the server, not the data.
    final transient =
        code.startsWith('PGRST00') ||
        const ['08', '40', '53', '57'].any(code.startsWith);
    return SyncFailure(
      transient ? SyncFailureKind.transient : SyncFailureKind.rejected,
      code,
    );
  }
  return const SyncFailure(SyncFailureKind.transient, 'unknown');
}

class SupabaseSyncRemote implements SyncRemote {
  SupabaseSyncRemote(this._client);

  final SupabaseClient _client;

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call().timeout(const Duration(seconds: 30));
    } on Object catch (e) {
      throw classifySyncError(e);
    }
  }

  @override
  Future<void> upsert(String table, List<WireRow> rows) => _guard(() async {
    if (table != 'businesses') {
      return _client.from(table).upsert(rows, onConflict: 'id');
    }
    // Businesses are created by the create_business RPC; clients may only
    // UPDATE the granted columns (BE-03), so no upsert here.
    for (final row in rows) {
      await _client
          .from(table)
          .update({
            for (final k in _businessColumns)
              if (row.containsKey(k)) k: row[k],
          })
          .eq('id', row['id']!);
    }
  });

  static const _businessColumns = [
    'name',
    'type',
    'owner_name',
    'whatsapp_phone',
    'currency',
    'timezone',
    'default_delivery_charge',
    'settings',
    'page_enabled',
    'page_paused_until',
    'page_settings',
    'updated_at',
    'deleted_at',
  ];

  @override
  Future<List<WireRow>> changedSince(
    String table, {
    required DateTime? since,
    required int limit,
  }) => _guard(() async {
    var q = _client.from(table).select();
    if (since != null) {
      q = q.gte('server_updated_at', since.toUtc().toIso8601String());
    }
    final rows = await q.order('server_updated_at').limit(limit);
    return [for (final r in rows) Map<String, Object?>.from(r)];
  });

  static const _proofs = 'payment-proofs';

  @override
  Future<void> uploadProof(String key, Uint8List jpeg) => _guard(
    () => _client.storage
        .from(_proofs)
        .uploadBinary(
          key,
          jpeg,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        ),
  );

  @override
  Future<void> uploadProductImage(String key, Uint8List jpeg) => _guard(
    () => _client.storage
        .from('product-images')
        .uploadBinary(
          key,
          jpeg,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        ),
  );

  @override
  Future<void> deleteProof(String key) =>
      _guard(() => _client.storage.from(_proofs).remove([key]));

  @override
  Future<String> proofUrl(String key) =>
      _guard(() => _client.storage.from(_proofs).createSignedUrl(key, 60));

  @override
  Future<void> refreshSession() => _guard(() => _client.auth.refreshSession());
}

final syncRemoteProvider = Provider<SyncRemote>(
  (ref) => SupabaseSyncRemote(Supabase.instance.client),
);

/// A 60-second viewing link for an uploaded payment proof (SYNC-04,
/// SEC §4); fails offline.
final FutureProviderFamily<String, String> proofUrlProvider = FutureProvider
    .autoDispose
    .family(
      (ref, key) => ref.watch(syncRemoteProvider).proofUrl(key),
    );
