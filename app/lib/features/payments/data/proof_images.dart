import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Longest side of a stored proof, in pixels (ARCH §7 step 6).
const proofMaxEdge = 1280;

/// JPEG quality for proofs (~100–200 KB; the bucket allows 1 MB).
const proofQuality = 70;

/// Payment screenshots on this phone (PAY-04, SEC §4): picked or shared
/// images are shrunk, re-encoded as JPEG without EXIF, and kept in the
/// app's private files until sync uploads them (SYNC-04).
class ProofImages {
  ProofImages({
    Future<Directory> Function()? directory,
    ImagePicker? picker,
  }) : _directory = directory ?? getApplicationSupportDirectory,
       _picker = picker ?? ImagePicker();

  final Future<Directory> Function() _directory;
  final ImagePicker _picker;

  /// Gallery or camera (the system camera app: no camera permission).
  /// Returns the stored proof's path, or null if cancelled.
  Future<String?> pick({required bool camera}) async {
    final file = await _picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
    );
    if (file == null) return null;
    try {
      return await store(file.path);
    } finally {
      if (camera) await _delete(file.path);
    }
  }

  /// Shrinks [source] into the proofs folder; the original is left alone.
  Future<String?> store(String source) async {
    final dir = Directory(p.join((await _directory()).path, 'proofs'));
    await dir.create(recursive: true);
    final target = p.join(dir.path, '${const Uuid().v7()}.jpg');
    final (w, h) = await _size(source);
    final scale = w == 0 || h == 0
        ? 1.0
        : (proofMaxEdge / (w > h ? w : h)).clamp(0.0, 1.0);
    final out = await FlutterImageCompress.compressAndGetFile(
      source,
      target,
      minWidth: (w * scale).round().clamp(1, proofMaxEdge),
      minHeight: (h * scale).round().clamp(1, proofMaxEdge),
      quality: proofQuality,
      // keepExif defaults to false: location and device data are dropped.
    );
    return out?.path;
  }

  /// Deletes a stored proof (payment deleted, or replaced).
  Future<void> discard(String path) => _delete(path);

  static Future<void> _delete(String path) async {
    final f = File(path);
    if (f.existsSync()) await f.delete();
  }

  static Future<(int, int)> _size(String path) async {
    try {
      final buffer = await ui.ImmutableBuffer.fromFilePath(path);
      final d = await ui.ImageDescriptor.encoded(buffer);
      final size = (d.width, d.height);
      d.dispose();
      buffer.dispose();
      return size;
    } on Object {
      return (0, 0);
    }
  }
}

final proofImagesProvider = Provider<ProofImages>((ref) => ProofImages());
