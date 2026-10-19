import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/data/synced_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/mappers/customer_mappers.dart';
import 'package:parchi/core/db/tables/synced_tables.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/utils/phone.dart';
import 'package:parchi/features/customers/domain/fuzzy.dart';

/// Another live customer already has this phone (PRD CUS-2: one customer
/// per phone per business). The UI offers to use [existing] instead.
class PhoneTakenException implements Exception {
  const PhoneTakenException(this.existing);
  final Customer existing;
}

class CustomerNameRequiredException implements Exception {
  const CustomerNameRequiredException();
}

/// Customers (CUS-02): phones normalized to E.164 and unique per business,
/// and fuzzy search.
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

  /// Normalizes the phone, enforces the name, and refuses a phone that
  /// belongs to another live customer.
  @override
  Future<Customer> upsert(Customer model) async {
    final name = model.name.trim();
    if (name.isEmpty) throw const CustomerNameRequiredException();
    final raw = model.phone?.trim() ?? '';
    final phone = raw.isEmpty ? null : (Phone.normalize(raw) ?? raw);
    if (phone != null && model.deletedAt == null) {
      final other = await findByPhone(phone);
      if (other != null && other.id != model.id) {
        throw PhoneTakenException(other);
      }
    }
    return super.upsert(model.copyWith(name: name, phone: phone));
  }

  /// Live customer with this phone (any input format).
  Future<Customer?> findByPhone(String phone) async {
    final e164 = Phone.normalize(phone) ?? phone;
    final row =
        await (live()
              ..where((c) => c.phone.equals(e164))
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : toDomain(row);
  }

  /// All live customers, alphabetical.
  Stream<List<Customer>> watchCustomers() =>
      (live()..orderBy([(c) => OrderingTerm.asc(c.name)])).watch().map(
        (rows) => rows.map(toDomain).toList(),
      );

  /// Fuzzy name search (typos, case, diacritics) plus phone digits.
  Future<List<Customer>> search(String query) async {
    final q = query.trim();
    final all = await (live()..orderBy([(c) => OrderingTerm.asc(c.name)]))
        .get();
    if (q.isEmpty) return all.map(toDomain).toList();
    final digits = q.replaceAll(RegExp(r'\D'), '');
    return [
      for (final r in all.map(toDomain))
        if (fuzzyNameMatch(r.name, q) ||
            (digits.length >= 4 && _phoneDigitsMatch(r.phone, digits)))
          r,
    ];
  }

  static bool _phoneDigitsMatch(String? phone, String digits) {
    if (phone == null) return false;
    final local = Phone.display(phone).replaceAll(RegExp(r'\D'), '');
    return phone.contains(digits) || local.contains(digits);
  }
}

/// Customer addresses (CUS-02): exactly one default per customer when any
/// exist.
class CustomerAddressRepository
    extends
        SyncedRepository<
          CustomerAddresses,
          CustomerAddressRow,
          CustomerAddress
        > {
  CustomerAddressRepository(super.db, {required super.businessId, super.clock});

  @override
  $CustomerAddressesTable get table => db.customerAddresses;
  @override
  CustomerAddressRow toRow(CustomerAddress model) => model.toRow();
  @override
  CustomerAddress toDomain(CustomerAddressRow row) => row.toDomain();
  @override
  Map<String, Object?> toWire(CustomerAddress model) => model.toWire();
  @override
  CustomerAddress stamp(
    CustomerAddress model, {
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) => model.copyWith(updatedAt: updatedAt, deletedAt: deletedAt);

  Future<List<CustomerAddress>> forCustomer(String customerId) async =>
      (await (live()
                ..where((a) => a.customerId.equals(customerId))
                ..orderBy([
                  (a) => OrderingTerm.desc(a.isDefault),
                  (a) => OrderingTerm.asc(a.createdAt),
                ]))
              .get())
          .map(toDomain)
          .toList();

  Stream<List<CustomerAddress>> watchForCustomer(String customerId) =>
      (live()
            ..where((a) => a.customerId.equals(customerId))
            ..orderBy([
              (a) => OrderingTerm.desc(a.isDefault),
              (a) => OrderingTerm.asc(a.createdAt),
            ]))
          .watch()
          .map((rows) => rows.map(toDomain).toList());

  Future<CustomerAddress?> defaultFor(String customerId) async =>
      (await forCustomer(customerId)).where((a) => a.isDefault).firstOrNull;

  /// The first address becomes default; a new default clears the others.
  @override
  Future<CustomerAddress> upsert(CustomerAddress model) =>
      db.transaction(() async {
        final siblings = (await forCustomer(
          model.customerId,
        )).where((a) => a.id != model.id).toList();
        final makeDefault = model.isDefault || siblings.isEmpty;
        if (makeDefault) {
          for (final s in siblings.where((s) => s.isDefault)) {
            await super.upsert(s.copyWith(isDefault: false));
          }
        }
        return super.upsert(model.copyWith(isDefault: makeDefault));
      });

  /// Deleting the default promotes the oldest remaining address.
  @override
  Future<void> softDelete(String id) => db.transaction(() async {
    final gone = await getById(id);
    await super.softDelete(id);
    if (gone == null || !gone.isDefault) return;
    final next = (await forCustomer(gone.customerId)).firstOrNull;
    if (next != null) await super.upsert(next.copyWith(isDefault: true));
  });
}

final customerRepositoryProvider = Provider<CustomerRepository>(
  (ref) => CustomerRepository(
    ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
  ),
);

final customerAddressRepositoryProvider = Provider<CustomerAddressRepository>(
  (ref) => CustomerAddressRepository(
    ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
  ),
);
