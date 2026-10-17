/// Columns every synced row has (ARCH §4). Repositories use these to stamp
/// `updatedAt`, soft-delete, and scope reads to the current business.
abstract interface class SyncedModel {
  String get id;
  String get businessId;
  DateTime get createdAt;
  DateTime get updatedAt;
  DateTime? get serverUpdatedAt;
  DateTime? get deletedAt;
}
