import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/mappers/catalog_mappers.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/core/sync/product_photo_sync.dart';
import 'package:parchi/features/catalog/data/product_repository.dart';

import '../../helpers/fake_sync_remote.dart';
import '../../helpers/sample_models.dart';

void main() {
  late AppDatabase db;
  late FakeSyncRemote remote;
  late ProductRepository products;
  late Directory dir;

  setUp(() {
    db = inMemoryDatabase();
    remote = FakeSyncRemote();
    products = ProductRepository(db, businessId: bizId);
    dir = Directory.systemTemp.createTempSync('photos');
  });
  tearDown(() async {
    await db.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  Future<Product> saved(String id, {bool public = true}) async {
    final file = File('${dir.path}/$id.jpg')..writeAsBytesSync([1, 2, 3]);
    final p = fullProduct().copyWith(
      id: id,
      isActive: true,
      deletedAt: null,
      isPublic: public,
      imagePath: file.path,
    );
    await products.upsert(p);
    return p;
  }

  Future<Product> local(String id) async => (await (db.select(
    db.products,
  )..where((p) => p.id.equals(id))).getSingle()).toDomain();

  test('uploads public photos the server lacks, once', () async {
    await saved('a');
    await saved('b', public: false);
    expect(await ProductPhotoSync(db: db, remote: remote).run(), isTrue);
    expect(remote.productImages.keys, ['$bizId/a.jpg']);
    expect((await local('a')).publicImagePath, '$bizId/a.jpg');
    expect((await local('b')).publicImagePath, isNull);

    remote.productImages.clear();
    await ProductPhotoSync(db: db, remote: remote).run();
    expect(remote.productImages, isEmpty);
  });
}
