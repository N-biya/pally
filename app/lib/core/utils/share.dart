import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the system share sheet with [text] and/or image [files] (prep
/// list, rider list). Swappable in tests.
typedef Sharer = Future<void> Function({String? text, List<String> files});

Future<void> shareWithSystem({String? text, List<String> files = const []}) =>
    SharePlus.instance.share(
      ShareParams(
        text: text,
        files: [for (final f in files) XFile(f, mimeType: 'image/png')],
      ),
    );

final sharerProvider = Provider<Sharer>((ref) => shareWithSystem);
