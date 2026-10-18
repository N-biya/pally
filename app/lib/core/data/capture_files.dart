import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// App-private folder for shared audio/images waiting for review
/// (SEC §7: copied in, deleted after save/discard or sign-out).
abstract final class CaptureFiles {
  static Future<Directory> dir() async =>
      Directory(p.join((await getApplicationCacheDirectory()).path, 'capture'));

  /// Deletes every capture file (sign-out).
  static Future<void> deleteAll({Future<Directory> Function()? at}) async {
    final d = await (at ?? dir)();
    if (d.existsSync()) await d.delete(recursive: true);
  }
}
