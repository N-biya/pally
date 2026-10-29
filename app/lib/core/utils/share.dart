import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the system share sheet with [text] and/or PNG or PDF [files]
/// (prep list, rider list, menu card). Swappable in tests.
typedef Sharer = Future<void> Function({String? text, List<String> files});

Future<void> shareWithSystem({String? text, List<String> files = const []}) =>
    SharePlus.instance.share(
      ShareParams(
        text: text,
        // share_plus rejects an empty list: text-only shares pass null.
        files: files.isEmpty
            ? null
            : [
                for (final f in files)
                  XFile(
                    f,
                    mimeType: f.endsWith('.pdf')
                        ? 'application/pdf'
                        : 'image/png',
                  ),
              ],
      ),
    );

final sharerProvider = Provider<Sharer>((ref) => shareWithSystem);
