import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  /// Rows changed after [since] (exclusive) by `server_updated_at`, oldest
  /// first. Throws [SyncFailure].
  Future<List<WireRow>> changedSince(
    String table, {
    required DateTime? since,
    required int limit,
  });

  /// Refreshes the auth session; throws [SyncFailure] if that fails.
  Future<void> refreshSession();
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
  Future<void> upsert(String table, List<WireRow> rows) =>
      _guard(() => _client.from(table).upsert(rows, onConflict: 'id'));

  @override
  Future<List<WireRow>> changedSince(
    String table, {
    required DateTime? since,
    required int limit,
  }) => _guard(() async {
    var q = _client.from(table).select();
    if (since != null) {
      q = q.gt('server_updated_at', since.toUtc().toIso8601String());
    }
    final rows = await q.order('server_updated_at').limit(limit);
    return [for (final r in rows) Map<String, Object?>.from(r)];
  });

  @override
  Future<void> refreshSession() => _guard(() => _client.auth.refreshSession());
}

final syncRemoteProvider = Provider<SyncRemote>(
  (ref) => SupabaseSyncRemote(Supabase.instance.client),
);
