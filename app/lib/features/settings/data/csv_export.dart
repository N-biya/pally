import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:parchi/core/config/constants.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/sync/wire.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:timezone/timezone.dart' as tz;

/// CSV export (SET-06, PRD SET-7, SEC §9): orders, order items, customers
/// and payments, built locally and zipped for the share sheet.
///
/// Each CSV is UTF-8 with a BOM so Excel shows Urdu correctly. Money is in
/// rupees with two decimals, times in Asia/Karachi. Deleted rows and the raw
/// WhatsApp message are left out.
class CsvExporter {
  CsvExporter(this._db);

  final AppDatabase _db;

  Future<Map<String, String>> buildCsvs(String businessId) async {
    final orders =
        await (_db.select(_db.orders)
              ..where((t) => t.businessId.equals(businessId))
              ..where((t) => t.deletedAt.isNull())
              ..orderBy([(t) => OrderingTerm.asc(t.orderNumber)]))
            .get();
    final items =
        await (_db.select(_db.orderItems)
              ..where((t) => t.businessId.equals(businessId))
              ..where((t) => t.deletedAt.isNull())
              ..orderBy([
                (t) => OrderingTerm.asc(t.orderId),
                (t) => OrderingTerm.asc(t.sortOrder),
              ]))
            .get();
    final customers =
        await (_db.select(_db.customers)
              ..where((t) => t.businessId.equals(businessId))
              ..where((t) => t.deletedAt.isNull())
              ..orderBy([(t) => OrderingTerm.asc(t.name)]))
            .get();
    final addresses =
        await (_db.select(_db.customerAddresses)
              ..where((t) => t.businessId.equals(businessId))
              ..where((t) => t.deletedAt.isNull()))
            .get();
    final payments =
        await (_db.select(_db.payments)
              ..where((t) => t.businessId.equals(businessId))
              ..where((t) => t.deletedAt.isNull())
              ..orderBy([(t) => OrderingTerm.asc(t.paidAt)]))
            .get();

    final numberById = {for (final o in orders) o.id: o.orderNumber};
    final nameById = {for (final c in customers) c.id: c.name};
    final phoneById = {for (final c in customers) c.id: _Phone(c.phone)};
    final addressById = <String, CustomerAddressRow>{};
    for (final a in addresses) {
      final current = addressById[a.customerId];
      if (current == null || (a.isDefault && !current.isDefault)) {
        addressById[a.customerId] = a;
      }
    }

    return {
      'orders.csv': toCsv([
        [
          'order_number',
          'created_at',
          'status',
          'customer',
          'phone',
          'delivery_type',
          'delivery_date',
          'time_from',
          'time_to',
          'address',
          'subtotal',
          'delivery_charge',
          'discount',
          'total',
          'payment_status',
          'notes',
          'cancelled_reason',
        ],
        for (final o in orders)
          [
            o.orderNumber,
            _time(o.createdAt),
            o.status.dbValue,
            nameById[o.customerId],
            phoneById[o.customerId],
            o.deliveryType.dbValue,
            _day(o.deliveryDate),
            _clock(o.windowStart),
            _clock(o.windowEnd),
            o.addressText,
            _Money(o.subtotal),
            _Money(o.deliveryCharge),
            _Money(o.discount),
            _Money(o.total),
            o.paymentStatus.dbValue,
            o.notes,
            o.cancelledReason,
          ],
      ]),
      'order_items.csv': toCsv([
        [
          'order_number',
          'item',
          'variant',
          'quantity',
          'unit_price',
          'line_total',
          'note',
        ],
        for (final i in items)
          if (numberById[i.orderId] case final number?)
            [
              number,
              i.itemName,
              i.variantName,
              _quantity(i.quantity),
              _Money(i.unitPrice),
              _Money(i.lineTotal),
              i.customNote,
            ],
      ]),
      'customers.csv': toCsv([
        ['name', 'phone', 'address', 'area', 'notes', 'added_at'],
        for (final c in customers)
          [
            c.name,
            _Phone(c.phone),
            addressById[c.id]?.addressText,
            addressById[c.id]?.area,
            c.notes,
            _time(c.createdAt),
          ],
      ]),
      'payments.csv': toCsv([
        [
          'order_number',
          'customer',
          'amount',
          'method',
          'kind',
          'reference',
          'paid_at',
        ],
        for (final pay in payments)
          [
            numberById[pay.orderId],
            nameById[pay.customerId],
            _Money(pay.amount),
            pay.method.dbValue,
            pay.kind.dbValue,
            pay.transactionRef,
            _time(pay.paidAt),
          ],
      ]),
    };
  }

  /// Writes `pally-export-<date>.zip` into the app's cache (replacing any
  /// earlier export, so old copies don't pile up) and returns its path.
  Future<String> writeZip(String businessId, {Directory? cacheDir}) async {
    final csvs = await buildCsvs(businessId);
    final archive = Archive();
    for (final MapEntry(:key, :value) in csvs.entries) {
      archive.addFile(ArchiveFile.bytes(key, withBom(value)));
    }
    final dir = Directory(
      p.join((cacheDir ?? await getTemporaryDirectory()).path, 'exports'),
    );
    if (dir.existsSync()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    final stamp = _date.format(_karachi(DateTime.now()));
    final file = File(p.join(dir.path, 'pally-export-$stamp.zip'));
    await file.writeAsBytes(ZipEncoder().encodeBytes(archive));
    return file.path;
  }
}

final csvExporterProvider = Provider<CsvExporter>(
  (ref) => CsvExporter(ref.watch(appDatabaseProvider)),
);

/// Opens the share sheet with the export zip. Swappable in tests.
typedef ZipSharer = Future<void> Function(String path);

final zipSharerProvider = Provider<ZipSharer>(
  (ref) =>
      (path) => SharePlus.instance.share(
        ShareParams(files: [XFile(path, mimeType: 'application/zip')]),
      ),
);

/// UTF-8 bytes with a byte-order mark, which Excel needs to read Urdu.
List<int> withBom(String text) => [0xEF, 0xBB, 0xBF, ...utf8.encode(text)];

/// RFC 4180 CSV with CRLF line ends. Text that a spreadsheet would run as a
/// formula (`=`, `+`, `-`, `@`, tab, CR) gets a leading `'` so a customer
/// name can't become a formula; numbers and money are written as-is.
String toCsv(List<List<Object?>> rows) {
  final out = StringBuffer();
  for (final row in rows) {
    out
      ..writeAll(row.map(_cell), ',')
      ..write('\r\n');
  }
  return out.toString();
}

String _cell(Object? value) {
  final text = switch (value) {
    null => '',
    _Money(:final paisa) => paisaToWire(paisa),
    _Phone(:final number) => number ?? '',
    num() => '$value',
    _ => _defuse('$value'),
  };
  return text.contains(RegExp('[",\r\n]'))
      ? '"${text.replaceAll('"', '""')}"'
      : text;
}

String _defuse(String text) =>
    text.startsWith(RegExp('[=+\\-@\t\r]')) ? "'$text" : text;

/// Normalized phone numbers (`+923001234567`) are digits only, so they skip
/// the formula guard and keep their `+`.
class _Phone {
  const _Phone(this.number);

  final String? number;
}

/// Marks an integer paisa cell for rupee formatting.
class _Money {
  const _Money(this.paisa);

  final int paisa;
}

final _date = DateFormat('yyyy-MM-dd');
final _dateTime = DateFormat('yyyy-MM-dd HH:mm');

tz.TZDateTime _karachi(DateTime when) =>
    tz.TZDateTime.from(when, tz.getLocation(businessTimeZone));

String _time(DateTime when) => _dateTime.format(_karachi(when));

/// Date-only columns are already calendar days (UTC midnight).
String? _day(DateTime? day) => day == null ? null : _date.format(day);

String? _clock(int? minutes) => minutes == null
    ? null
    : '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
          '${(minutes % 60).toString().padLeft(2, '0')}';

/// `2.0` → `2`, `0.5` → `0.5`.
num _quantity(double q) => q == q.roundToDouble() ? q.toInt() : q;
