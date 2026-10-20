import 'package:drift/drift.dart';
import 'package:parchi/core/db/converters.dart';
import 'package:parchi/core/models/enums.dart';

/// Pending pushes (ARCH §5): one entry per local write, in creation order.
@DataClassName('OutboxEntry')
@TableIndex(name: 'outbox_row_idx', columns: {#targetTable, #rowId})
class Outbox extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get targetTable => text().named('table_name')();
  TextColumn get rowId => text()();
  TextColumn get op => text().map(const DbEnumConverter(OutboxOp.values))();

  /// The full row as Supabase JSON (paisa already converted).
  TextColumn get payloadJson => text()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();

  /// Backoff: not retried before this time (null = now).
  DateTimeColumn get nextAttemptAt => dateTime().nullable()();

  /// Rejected by the server (validation, RLS): kept for Settings → Sync,
  /// skipped by push until retried by hand (SYNC-01).
  BoolColumn get failed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
}

/// Pull cursor per table (ARCH §5).
@DataClassName('SyncStateRow')
class SyncState extends Table {
  TextColumn get targetTable => text().named('table_name')();
  DateTimeColumn get lastPulledAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {targetTable};
}

/// Shared items waiting for parse/review (ARCH §4.2). Local only.
@DataClassName('CaptureDraftRow')
class CaptureDrafts extends Table {
  TextColumn get id => text()();
  TextColumn get inputType =>
      text().map(const DbEnumConverter(CaptureInputType.values))();
  TextColumn get body => text().named('text').nullable()();
  TextColumn get audioPath => text().nullable()();
  TextColumn get imagePath => text().nullable()();
  TextColumn get status => text()
      .map(const DbEnumConverter(CaptureDraftStatus.values))
      .withDefault(const Constant('queued'))();
  TextColumn get parseResultJson => text().nullable()();
  TextColumn get error => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  /// How it came in (`orders.source` once saved): shared WhatsApp text or
  /// voice, or pasted in the app. Null on v1 rows (treated as shared).
  TextColumn get source =>
      text().map(const DbEnumConverter(OrderSource.values)).nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Prep-list tick boxes (ARCH §4.2). Local only.
@DataClassName('PrepCheckRow')
class PrepChecks extends Table {
  TextColumn get date => text().map(const DateOnlyConverter())();
  TextColumn get productKey => text()();
  BoolColumn get checked => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {date, productKey};
}
