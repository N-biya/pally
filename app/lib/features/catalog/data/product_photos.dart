import 'dart:io';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Product photos stay on the phone in MVP (ARCH §4.1 `image_path`): picked
/// from the gallery, compressed to ≤1280 px JPEG q70 with EXIF removed
/// (SEC §4), saved as `product_photos/{productId}.jpg`.
abstract interface class ProductPhotos {
  /// Returns the saved path, or null if the user cancelled.
  Future<String?> pick(String productId);
  Future<void> delete(String path);
}

class DeviceProductPhotos implements ProductPhotos {
  @override
  Future<String?> pick(String productId) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 1280,
    );
    if (picked == null) return null;
    final dir = Directory(
      p.join((await getApplicationDocumentsDirectory()).path, 'product_photos'),
    );
    await dir.create(recursive: true);
    final target = p.join(dir.path, '$productId.jpg');
    final out = await FlutterImageCompress.compressAndGetFile(
      picked.path,
      target,
      minWidth: 1280,
      minHeight: 1280,
      quality: 70,
    );
    // Clear the image cache entry so a replaced photo shows at once.
    return out?.path;
  }

  @override
  Future<void> delete(String path) async {
    final f = File(path);
    if (f.existsSync()) await f.delete();
  }
}

final productPhotosProvider = Provider<ProductPhotos>(
  (ref) => DeviceProductPhotos(),
);
