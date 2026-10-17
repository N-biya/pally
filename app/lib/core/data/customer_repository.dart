import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/data/synced_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/mappers/customer_mappers.dart';
import 'package:parchi/core/db/tables/synced_tables.dart';
import 'package:parchi/core/models/customer.dart';

/// Customers (DB-03 base). CUS-02 adds phone lookup and addresses.
class CustomerRepository
    extends SyncedRepository<Customers, CustomerRow, Customer> {
  CustomerRepository(super.db, {required super.businessId, super.clock});

  @override
  $CustomersTable get table => db.customers;

  @override
  CustomerRow toRow(Customer model) => model.toRow();

  @override
  Customer toDomain(CustomerRow row) => row.toDomain();

  @override
  Map<String, Object?> toWire(Customer model) => model.toWire();

  @override
  Customer stamp(
    Customer model, {
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) => model.copyWith(updatedAt: updatedAt, deletedAt: deletedAt);
}

final customerRepositoryProvider = Provider<CustomerRepository>(
  (ref) => CustomerRepository(
    ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
  ),
);
