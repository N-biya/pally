import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:uuid/uuid.dart';

/// Shared captures waiting for parse/review (ARCH §4.2). Local only: no
/// business id (a share can arrive signed out) and no outbox.
class CaptureDraftRepository {
  CaptureDraftRepository(this.db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final DateTime Function() _clock;

  Future<CaptureDraftRow> _insert(CaptureDraftsCompanion row) async {
    await db.into(db.captureDrafts).insert(row);
    return (await get(row.id.value))!;
  }

  /// A text draft holds the raw message; redaction happens at parse time
  /// (CAP-02) so the original stays for "Original message".
  Future<CaptureDraftRow> addText(
    String text, {
    OrderSource source = OrderSource.whatsappText,
  }) => _insert(
    CaptureDraftsCompanion.insert(
      id: const Uuid().v7(),
      inputType: CaptureInputType.text,
      body: Value(text),
      source: Value(source),
      createdAt: _clock().toUtc(),
    ),
  );

  Future<CaptureDraftRow> addAudio(String path) => _insert(
    CaptureDraftsCompanion.insert(
      id: const Uuid().v7(),
      inputType: CaptureInputType.audio,
      audioPath: Value(path),
      source: const Value(OrderSource.whatsappVoice),
      createdAt: _clock().toUtc(),
    ),
  );

  /// A payment screenshot shared alongside other items (PAY-04 picks it
  /// up from the queue).
  Future<CaptureDraftRow> addImage(String path) => _insert(
    CaptureDraftsCompanion.insert(
      id: const Uuid().v7(),
      inputType: CaptureInputType.image,
      imagePath: Value(path),
      createdAt: _clock().toUtc(),
    ),
  );

  Future<CaptureDraftRow?> get(String id) => (db.select(
    db.captureDrafts,
  )..where((d) => d.id.equals(id))).getSingleOrNull();

  Stream<CaptureDraftRow?> watch(String id) => (db.select(
    db.captureDrafts,
  )..where((d) => d.id.equals(id))).watchSingleOrNull();

  /// Drafts waiting to be read, oldest first.
  Future<List<CaptureDraftRow>> queued() =>
      (db.select(db.captureDrafts)
            ..where((d) => d.status.equalsValue(CaptureDraftStatus.queued))
            ..orderBy([(d) => OrderingTerm.asc(d.createdAt)]))
          .get();

  /// Drafts still in play (not saved or discarded), newest first.
  Stream<List<CaptureDraftRow>> watchOpen() =>
      (db.select(db.captureDrafts)
            ..where(
              (d) => d.status.isNotInValues([
                CaptureDraftStatus.saved,
                CaptureDraftStatus.discarded,
              ]),
            )
            ..orderBy([(d) => OrderingTerm.desc(d.createdAt)]))
          .watch();

  Future<void> setStatus(
    String id,
    CaptureDraftStatus status, {
    String? parseResultJson,
    String? error,
  }) => (db.update(db.captureDrafts)..where((d) => d.id.equals(id))).write(
    CaptureDraftsCompanion(
      status: Value(status),
      parseResultJson: parseResultJson == null
          ? const Value.absent()
          : Value(parseResultJson),
      error: Value(error),
    ),
  );

  /// Saved or discarded: the draft is closed and its files deleted
  /// (SEC §9: audio only lives until the order is saved or dropped).
  Future<void> close(String id, CaptureDraftStatus status) async {
    assert(
      status == CaptureDraftStatus.saved ||
          status == CaptureDraftStatus.discarded,
      'close with saved or discarded',
    );
    final d = await get(id);
    await setStatus(id, status);
    for (final path in [d?.audioPath, d?.imagePath]) {
      if (path == null) continue;
      final f = File(path);
      if (f.existsSync()) await f.delete();
    }
  }
}

final captureDraftRepositoryProvider = Provider<CaptureDraftRepository>(
  (ref) => CaptureDraftRepository(ref.watch(appDatabaseProvider)),
);
