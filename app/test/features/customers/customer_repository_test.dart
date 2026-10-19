import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/features/customers/domain/fuzzy.dart';

import '../../helpers/sample_models.dart';

void main() {
  group('fuzzy search helpers', () {
    test('folds case, Latin accents and Urdu diacritics', () {
      expect(foldForSearch('  Ayèsha   KHAN '), 'ayesha khan');
      expect(foldForSearch('عائشَہ'), 'عائشہ');
    });

    test('levenshtein, capped', () {
      expect(levenshtein('ayesha', 'aisha'), 2);
      expect(levenshtein('kitten', 'sitting'), 3);
      expect(levenshtein('a', 'abcdef'), 3, reason: 'early exit');
    });

    test('name matching: substring, typos ≤ 2, short queries exact', () {
      expect(fuzzyNameMatch('Ayesha Khan', 'khan'), isTrue);
      expect(fuzzyNameMatch('Ayesha Khan', 'Aisha'), isTrue);
      expect(fuzzyNameMatch('Ayesha Khan', 'Ayeshaa Khan'), isTrue);
      expect(fuzzyNameMatch('Ayesha Khan', 'Zainab'), isFalse);
      expect(fuzzyNameMatch('Ali Raza', 'Ali'), isTrue);
      expect(fuzzyNameMatch('Ali Raza', 'Ala'), isFalse);
      expect(fuzzyNameMatch('عائشہ خان', 'عائشَہ'), isTrue);
    });
  });

  late AppDatabase db;
  late CustomerRepository customers;
  late CustomerAddressRepository addresses;

  setUp(() {
    db = inMemoryDatabase();
    var tick = 0;
    DateTime clock() => DateTime.utc(2026, 10, 19, 9, 0, tick++);
    customers = CustomerRepository(db, businessId: bizId, clock: clock);
    addresses = CustomerAddressRepository(db, businessId: bizId, clock: clock);
  });
  tearDown(() => db.close());

  Customer customer(String id, String name, {String? phone}) => Customer(
    id: id,
    businessId: bizId,
    name: name,
    phone: phone,
    createdAt: t0,
    updatedAt: t0,
  );

  group('customers', () {
    test('phone is stored as E.164 and name trimmed', () async {
      await customers.upsert(customer('c1', '  Sana ', phone: '0300-1234567'));
      final c = (await customers.getById('c1'))!;
      expect((c.name, c.phone), ('Sana', '+923001234567'));
    });

    test('a phone used by another customer is refused, any format', () async {
      await customers.upsert(customer('c1', 'Sana', phone: '03001234567'));
      await expectLater(
        customers.upsert(customer('c2', 'Sana B', phone: '+92 300 1234567')),
        throwsA(
          isA<PhoneTakenException>().having((e) => e.existing.id, 'id', 'c1'),
        ),
      );
      // Same customer may be saved again; phone-less customers are fine.
      await customers.upsert(
        customer('c1', 'Sana Ahmed', phone: '0300 1234567'),
      );
      await customers.upsert(customer('c3', 'Walk-in'));
      await customers.upsert(customer('c4', 'Walk-in 2'));
    });

    test('a deleted customer frees its phone', () async {
      await customers.upsert(customer('c1', 'Old', phone: '03001234567'));
      await customers.softDelete('c1');
      await customers.upsert(customer('c2', 'New', phone: '03001234567'));
      expect((await customers.findByPhone('0300 1234567'))?.id, 'c2');
    });

    test('name is required', () {
      expect(
        () => customers.upsert(customer('c1', '  ')),
        throwsA(isA<CustomerNameRequiredException>()),
      );
    });

    test('search by fuzzy name or phone digits', () async {
      await customers.upsert(
        customer('a', 'Ayesha Khan', phone: '03001234567'),
      );
      await customers.upsert(
        customer('b', 'Bilal Ahmed', phone: '03217654321'),
      );
      await customers.upsert(customer('c', 'Zainab'));

      Future<List<String>> ids(String q) async =>
          (await customers.search(q)).map((c) => c.id).toList();
      expect(await ids(''), ['a', 'b', 'c']);
      expect(await ids('aisha'), ['a']);
      expect(await ids('ahmad'), ['b']);
      expect(await ids('7654'), ['b']);
      expect(await ids('0300 123'), ['a']);
      expect(await ids('xyz'), isEmpty);
    });
  });

  group('addresses and the default', () {
    CustomerAddress address(String id, {bool isDefault = false}) =>
        CustomerAddress(
          id: id,
          businessId: bizId,
          customerId: 'c1',
          addressText: 'House $id',
          isDefault: isDefault,
          createdAt: t0,
          updatedAt: t0,
        );

    Future<List<(String, bool)>> state() async => (await addresses.forCustomer(
      'c1',
    )).map((a) => (a.id, a.isDefault)).toList();

    test('the first address becomes the default', () async {
      await addresses.upsert(address('a1'));
      expect(await state(), [('a1', true)]);
      await addresses.upsert(address('a2'));
      expect((await addresses.defaultFor('c1'))?.id, 'a1');
    });

    test('a new default clears the old one', () async {
      await addresses.upsert(address('a1'));
      await addresses.upsert(address('a2', isDefault: true));
      expect(await state(), [('a2', true), ('a1', false)]);
    });

    test('deleting the default promotes another', () async {
      await addresses.upsert(address('a1'));
      await addresses.upsert(address('a2'));
      await addresses.softDelete('a1');
      expect(await state(), [('a2', true)]);
    });
  });
}
