import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/customer_mappers.dart';
import 'package:parchi/core/db/mappers/order_mappers.dart';
import 'package:parchi/core/db/mappers/payment_messaging_mappers.dart';
import 'package:parchi/features/settings/data/csv_export.dart';

import '../../helpers/sample_models.dart';

void main() {
  group('toCsv', () {
    test('quotes commas, quotes and new lines; CRLF rows', () {
      expect(
        toCsv([
          ['a,b', 'say "hi"', 'two\nlines', null, 3],
        ]),
        '"a,b","say ""hi""","two\nlines",,3\r\n',
      );
    });

    test('defuses text a spreadsheet would run as a formula', () {
      expect(
        toCsv([
          ['=HYPERLINK("x")', '+1', '-2', '@SUM', 'Sana'],
        ]),
        '"\'=HYPERLINK(""x"")",\'+1,\'-2,\'@SUM,Sana\r\n',
      );
    });

    test('BOM prefix, Urdu kept as UTF-8', () {
      final bytes = withBom('نام\r\n');
      expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(bytes.skip(3).toList()), 'نام\r\n');
    });
  });

  group('CsvExporter', () {
    late AppDatabase db;
    setUp(() async {
      db = inMemoryDatabase();
      final live = fullCustomer().copyWith(deletedAt: null, name: 'عائشہ');
      await db.into(db.customers).insert(live.toRow());
      await db
          .into(db.customerAddresses)
          .insert(fullAddress().copyWith(deletedAt: null).toRow());
      await db
          .into(db.customers)
          .insert(
            fullCustomer().copyWith(id: 'gone', name: 'Deleted').toRow(),
          );
      await db
          .into(db.orders)
          .insert(fullOrder().copyWith(deletedAt: null).toRow());
      await db
          .into(db.orderItems)
          .insert(fullItem().copyWith(deletedAt: null).toRow());
      await db
          .into(db.payments)
          .insert(fullPayment().copyWith(deletedAt: null).toRow());
    });
    tearDown(() => db.close());

    test('four CSVs, live rows only, rupees and Karachi time', () async {
      final csvs = await CsvExporter(db).buildCsvs(bizId);
      expect(csvs.keys, [
        'orders.csv',
        'order_items.csv',
        'customers.csv',
        'payments.csv',
      ]);

      final orders = csvs['orders.csv']!.split('\r\n');
      expect(orders[0], startsWith('order_number,created_at,status,'));
      // t0 is 09:30 UTC → 14:30 in Karachi.
      expect(
        orders[1],
        startsWith(
          [
            '1024,2026-10-17 14:30,out_for_delivery,عائشہ,+923001234567',
            'pickup,2026-10-18,16:00,18:30,House 12',
            '4800.00,250.00,100.50,4949.50,',
          ].join(','),
        ),
      );
      expect(csvs['orders.csv'], isNot(contains('maps.example')));

      final customers = csvs['customers.csv']!;
      expect(customers, contains('House 12, Street 4'));
      expect(customers, isNot(contains('Deleted')));

      expect(csvs['payments.csv'], contains('1024,عائشہ,2000.50,'));
      expect(csvs['order_items.csv']!.split('\r\n')[1], startsWith('1024,'));
    });

    test('zip holds the four files with a BOM', () async {
      final tmp = await Directory.systemTemp.createTemp('export_test');
      addTearDown(() => tmp.delete(recursive: true));
      final path = await CsvExporter(db).writeZip(bizId, cacheDir: tmp);
      expect(path, endsWith('.zip'));

      final zip = ZipDecoder().decodeBytes(File(path).readAsBytesSync());
      expect(zip.files.map((f) => f.name), hasLength(4));
      expect(zip.findFile('orders.csv')!.content.take(3), [0xEF, 0xBB, 0xBF]);

      // A second export replaces the first.
      await CsvExporter(db).writeZip(bizId, cacheDir: tmp);
      expect(Directory('${tmp.path}/exports').listSync(), hasLength(1));
    });
  });
}
