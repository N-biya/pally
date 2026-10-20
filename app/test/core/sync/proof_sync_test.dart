import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/payment_messaging_mappers.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/core/sync/proof_sync.dart';
import 'package:parchi/core/sync/pull_engine.dart';
import 'package:parchi/core/sync/sync_controller.dart';
import 'package:parchi/core/sync/sync_remote.dart';

import '../../helpers/fake_sync_remote.dart';
import '../../helpers/sample_models.dart';

void main() {
  late AppDatabase db;
  late FakeSyncRemote remote;
  late PaymentRepository payments;
  late Directory dir;

  setUp(() async {
    db = inMemoryDatabase();
    remote = FakeSyncRemote();
    payments = PaymentRepository(db, businessId: bizId);
    dir = Directory.systemTemp.createTempSync('proofs');
    await OrderRepository(
      db,
      businessId: bizId,
    ).upsert(minimalOrder().copyWith(id: 'o1'));
  });
  tearDown(() async {
    await db.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  Future<File> proofFile() async =>
      File('${dir.path}/p.jpg')..writeAsBytesSync([1, 2, 3]);

  Payment pay({String? proof, DateTime? deletedAt}) => Payment(
    id: 'pay1',
    businessId: bizId,
    orderId: 'o1',
    amountPaisa: 1000,
    method: PaymentMethod.jazzcash,
    kind: PaymentKind.advance,
    paidAt: t0,
    proofPath: proof,
    createdAt: t0,
    updatedAt: t0,
    deletedAt: deletedAt,
  );

  Future<Payment> local() async => (await (db.select(
    db.payments,
  )..where((p) => p.id.equals('pay1'))).getSingle()).toDomain();

  test('uploads, points the payment at the key, deletes the file', () async {
    final f = await proofFile();
    await payments.upsert(pay(proof: f.path));
    expect(await runSync(db, remote), isTrue);
    const key = '$bizId/pay1.jpg';
    expect(remote.proofs[key], [1, 2, 3]);
    expect((await local()).proofPath, key);
    expect(f.existsSync(), isFalse);
    // The server row carries the key.
    expect(remote.rows['payments']!['pay1']!['proof_path'], key);
  });

  test(
    'offline: kept for later; the server never gets a device path',
    () async {
      final f = await proofFile();
      await payments.upsert(pay(proof: f.path));
      remote.proofFailure = const SyncFailure(
        SyncFailureKind.transient,
        'network',
      );
      expect(await runSync(db, remote), isFalse);
      expect(f.existsSync(), isTrue);
      expect((await local()).proofPath, f.path); // pull didn't drop it
      expect(remote.rows['payments']!['pay1']!['proof_path'], isNull);

      expect(await runSync(db, remote), isTrue);
      expect((await local()).proofPath, '$bizId/pay1.jpg');
    },
  );

  test('deleting a payment deletes its uploaded image (SEC §9)', () async {
    final f = await proofFile();
    await payments.upsert(pay(proof: f.path));
    await runSync(db, remote);
    await payments.softDelete('pay1');
    await runSync(db, remote);
    expect(remote.deletedProofs, ['$bizId/pay1.jpg']);
    expect(remote.proofs, isEmpty);
    expect((await local()).proofPath, isNull);
  });

  test('a deleted payment never uploads; its file is removed', () async {
    final f = await proofFile();
    await db
        .into(db.payments)
        .insert(pay(proof: f.path, deletedAt: t1).toRow());
    expect(await ProofSync(db: db, remote: remote).run(), isTrue);
    expect(remote.proofs, isEmpty);
    expect(f.existsSync(), isFalse);
  });

  test('a missing file is forgotten, not retried forever', () async {
    await payments.upsert(pay(proof: '${dir.path}/gone.jpg'));
    expect(await ProofSync(db: db, remote: remote).run(), isTrue);
    expect((await local()).proofPath, isNull);
  });

  test('wire: a device path is never sent', () {
    expect(
      pay(proof: '/data/user/0/proofs/x.jpg').toWire()['proof_path'],
      null,
    );
    expect(
      pay(proof: '$bizId/pay1.jpg').toWire()['proof_path'],
      '$bizId/pay1.jpg',
    );
  });

  test('pull keeps a local-only proof when the server has none', () async {
    final f = await proofFile();
    await db.into(db.payments).insert(pay(proof: f.path).toRow());
    remote.seed(
      'payments',
      pay().copyWith(updatedAt: t1, note: 'edited elsewhere').toWire(),
    );
    await PullEngine(db: db, remote: remote).pull();
    final p = await local();
    expect(p.note, 'edited elsewhere');
    expect(p.proofPath, f.path);
  });
}
