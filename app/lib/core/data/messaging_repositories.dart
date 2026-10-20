import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/data/synced_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/mappers/payment_messaging_mappers.dart';
import 'package:parchi/core/db/tables/synced_tables.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/messaging.dart';

/// Message templates (MSG). Defaults are seeded by `create_business` on the
/// server and arrive by sync; sellers edit them and add custom ones.
class MessageTemplateRepository
    extends
        SyncedRepository<
          MessageTemplates,
          MessageTemplateRow,
          MessageTemplate
        > {
  MessageTemplateRepository(super.db, {required super.businessId, super.clock});

  @override
  $MessageTemplatesTable get table => db.messageTemplates;
  @override
  MessageTemplateRow toRow(MessageTemplate model) => model.toRow();
  @override
  MessageTemplate toDomain(MessageTemplateRow row) => row.toDomain();
  @override
  Map<String, Object?> toWire(MessageTemplate model) => model.toWire();
  @override
  MessageTemplate stamp(
    MessageTemplate model, {
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) => model.copyWith(updatedAt: updatedAt, deletedAt: deletedAt);

  /// Live templates by kind, then language, then title.
  Stream<List<MessageTemplate>> watchAllSorted() =>
      (live()..orderBy([
            (t) => OrderingTerm.asc(t.kind),
            (t) => OrderingTerm.asc(t.language),
            (t) => OrderingTerm.asc(t.title),
          ]))
          .watch()
          .map((rows) => [for (final r in rows) r.toDomain()]);
}

/// What was opened in WhatsApp (MSG-5): the order's "sent" log.
class MessageLogRepository
    extends SyncedRepository<MessageLog, MessageLogRow, MessageLogEntry> {
  MessageLogRepository(super.db, {required super.businessId, super.clock});

  @override
  $MessageLogTable get table => db.messageLog;
  @override
  MessageLogRow toRow(MessageLogEntry model) => model.toRow();
  @override
  MessageLogEntry toDomain(MessageLogRow row) => row.toDomain();
  @override
  Map<String, Object?> toWire(MessageLogEntry model) => model.toWire();
  @override
  MessageLogEntry stamp(
    MessageLogEntry model, {
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) => model.copyWith(updatedAt: updatedAt, deletedAt: deletedAt);

  /// An order's log, newest first.
  Stream<List<MessageLogEntry>> watchForOrder(String orderId) =>
      (live()
            ..where((l) => l.orderId.equals(orderId))
            ..orderBy([(l) => OrderingTerm.desc(l.openedAt)]))
          .watch()
          .map((rows) => [for (final r in rows) r.toDomain()]);

  /// Logs that WhatsApp (or the share sheet) was opened for a message.
  Future<MessageLogEntry> record({
    required String id,
    required DateTime at,
    String? orderId,
    String? customerId,
    TemplateKind? kind,
  }) => upsert(
    MessageLogEntry(
      id: id,
      businessId: businessId,
      openedAt: at,
      orderId: orderId,
      customerId: customerId,
      templateKind: kind,
      createdAt: at,
      updatedAt: at,
    ),
  );
}

final messageTemplateRepositoryProvider = Provider<MessageTemplateRepository>(
  (ref) => MessageTemplateRepository(
    ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
  ),
);

final messageLogRepositoryProvider = Provider<MessageLogRepository>(
  (ref) => MessageLogRepository(
    ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
  ),
);
