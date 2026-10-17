import 'package:parchi/core/models/synced_model.dart';
import 'package:parchi/core/sync/wire.dart';

/// Wire JSON is Supabase/PostgREST rows: snake_case Postgres column names.
typedef WireRow = Map<String, Object?>;

/// Shared columns for an outgoing row. `server_updated_at` is never sent:
/// the server owns it.
WireRow baseToWire(SyncedModel m, {bool scoped = true}) => {
  'id': m.id,
  if (scoped) 'business_id': m.businessId,
  'created_at': timestampToWire(m.createdAt),
  'updated_at': timestampToWire(m.updatedAt),
  'deleted_at': m.deletedAt == null ? null : timestampToWire(m.deletedAt!),
};

/// Typed readers for incoming wire rows.
extension WireRead on WireRow {
  String str(String k) => this[k]! as String;
  String? strOrNull(String k) => this[k] as String?;
  int integer(String k) => (this[k]! as num).toInt();
  bool boolean(String k) => this[k]! as bool;
  DateTime ts(String k) => timestampFromWire(this[k]);
  DateTime? tsOrNull(String k) => nullableTimestampFromWire(this[k]);
  int paisa(String k) => paisaFromWire(this[k]);
}
