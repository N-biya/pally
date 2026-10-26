import 'dart:io';

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/payment_messaging_mappers.dart';
import 'package:parchi/core/models/transaction_ref.dart';

import '../../helpers/sample_models.dart';

/// PSEC-01 (PRD PAY-7): one normalisation rule, and the block it enables.
/// The same examples are used by the server suite (rls_security_test.sql).
const Map<String, String?> vectors = {
  'TX-123': 'TX123',
  'tx 123': 'TX123',
  ' Tx123 ': 'TX123',
  'tx\t12-3\n': 'TX123',
  '53941835885': '53941835885',
  '  ': null,
  '---': null,
};

/// Dates are stored as ISO-8601 text in this database.
const _when = '2026-10-24T00:00:00.000Z';

void main() {
  test('normalisation', () {
    vectors.forEach((raw, norm) {
      expect(normalizeTransactionRef(raw), norm, reason: raw);
    });
    expect(normalizeTransactionRef(null), isNull);
  });

  group('database', () {
    late AppDatabase db;
    late PaymentRepository repo;
    setUp(() {
      db = inMemoryDatabase();
      repo = PaymentRepository(db, businessId: bizId);
    });
    tearDown(() => db.close());

    test('SQLite computes the same normalised value', () async {
      for (final MapEntry(key: raw, value: norm) in vectors.entries) {
        final row = await db
            .customSelect(
              'SELECT ${transactionRefNormSqlite.replaceAll('transaction_ref', '?')} AS n',
              variables: [Variable.withString(raw)],
            )
            .getSingle();
        expect(row.readNullable<String>('n'), norm, reason: raw);
      }
    });

    test('repository refuses a second live payment with the same ID', () async {
      await repo.upsert(
        fullPayment().copyWith(
          id: 'p1',
          transactionRef: 'TX-123',
          deletedAt: null,
        ),
      );
      await expectLater(
        repo.upsert(
          fullPayment().copyWith(
            id: 'p2',
            transactionRef: 'tx 123',
            deletedAt: null,
          ),
        ),
        throwsA(
          isA<DuplicateTransactionRefException>().having(
            (e) => e.existingPaymentId,
            'existing',
            'p1',
          ),
        ),
      );
      // Editing the same payment, or a blank ID, is fine.
      await repo.upsert(
        fullPayment().copyWith(
          id: 'p1',
          transactionRef: 'TX123',
          deletedAt: null,
        ),
      );
      await repo.upsert(
        fullPayment().copyWith(id: 'p3', transactionRef: '  ', deletedAt: null),
      );
      expect((await repo.findByTransactionRef('tx-123'))!.id, 'p1');
    });

    test('a deleted payment frees its ID', () async {
      final p = await repo.upsert(
        fullPayment().copyWith(
          id: 'p1',
          transactionRef: 'TX1',
          deletedAt: null,
        ),
      );
      await repo.softDelete(p.id);
      await repo.upsert(
        fullPayment().copyWith(
          id: 'p2',
          transactionRef: 'TX1',
          deletedAt: null,
        ),
      );
      expect((await repo.findByTransactionRef('TX1'))!.id, 'p2');
    });

    test("sync can still store another phone's payment with the ID", () async {
      // Phone A recorded TX5 offline; phone B's TX5 arrives by pull. The
      // pull must not fail (the server already refused A's copy, which
      // shows in Settings → Sync).
      await repo.upsert(
        fullPayment().copyWith(
          id: 'mine',
          transactionRef: 'TX5',
          deletedAt: null,
        ),
      );
      await db
          .into(db.payments)
          .insert(
            fullPayment()
                .copyWith(id: 'theirs', transactionRef: 'tx-5', deletedAt: null)
                .toRow(),
          );
      expect(await db.select(db.payments).get(), hasLength(2));
    });
  });

  group('migration v3 → v4', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('txref'));
    // Windows may hold the file a moment after close; temp is fine to leave.
    tearDown(() async {
      try {
        await dir.delete(recursive: true);
      } on FileSystemException {
        // ignored
      }
    });

    /// A real database file as a v3 phone has it: current schema minus the
    /// v4 column and index (and anything newer), with `user_version` 3.
    Future<File> v3File({List<String> refs = const []}) async {
      final file = File('${dir.path}/app.db');
      final db = AppDatabase(NativeDatabase(file));
      // Later versions' tables didn't exist yet either (v5: expenses).
      await db.customStatement('DROP TABLE expenses');
      await db.customStatement('DROP TABLE ingredients');
      await db.customStatement('DROP TABLE recipe_lines');
      await db.customStatement(
        'ALTER TABLE businesses DROP COLUMN public_slug',
      );
      await db.customStatement(
        'ALTER TABLE businesses DROP COLUMN page_enabled',
      );
      await db.customStatement(
        'ALTER TABLE businesses DROP COLUMN page_paused_until',
      );
      await db.customStatement(
        'ALTER TABLE businesses DROP COLUMN page_settings',
      );
      await db.customStatement('ALTER TABLE products DROP COLUMN is_public');
      await db.customStatement(
        'ALTER TABLE products DROP COLUMN public_image_path',
      );
      await db.customStatement('DROP INDEX IF EXISTS payments_txref_norm_idx');
      await db.customStatement(
        'ALTER TABLE payments DROP COLUMN transaction_ref_norm',
      );
      for (final (i, ref) in refs.indexed) {
        await db.customStatement(
          'INSERT INTO payments (id, business_id, order_id, amount, method, '
          'kind, transaction_ref, paid_at, created_at, updated_at) '
          "VALUES ('p$i', '$bizId', 'o1', 1000, 'cash', 'advance', '$ref', "
          "'$_when', '$_when', '$_when')",
        );
      }
      await db.customStatement('PRAGMA user_version = 3');
      await db.close();
      return file;
    }

    test('upgrades a v3 phone: column added, lookup index built', () async {
      final file = await v3File(refs: ['TX-1']);
      final db = AppDatabase(NativeDatabase(file));
      final row = await db.select(db.payments).getSingle();
      expect(row.transactionRefNorm, 'TX1');
      final idx = await db
          .customSelect(
            'SELECT name FROM sqlite_master '
            "WHERE name = 'payments_txref_norm_idx'",
          )
          .get();
      expect(idx, hasLength(1));
      await db.close();
    });

    test('a phone that still holds old duplicates upgrades fine', () async {
      final file = await v3File(refs: ['TX9', 'tx-9']);
      final db = AppDatabase(NativeDatabase(file));
      final rows = await db.select(db.payments).get();
      expect(rows.map((r) => r.transactionRefNorm), ['TX9', 'TX9']);
      // New saves with that ID are still refused.
      await expectLater(
        PaymentRepository(db, businessId: bizId).upsert(
          fullPayment().copyWith(
            id: 'new',
            transactionRef: 'TX9',
            deletedAt: null,
          ),
        ),
        throwsA(isA<DuplicateTransactionRefException>()),
      );
      await db.close();
    });
  });
}
