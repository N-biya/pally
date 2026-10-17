import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show Brightness;

/// Third-party brand colours that are not part of the token table.
abstract final class BrandColors {
  /// WhatsApp icon colour. Light mode uses WhatsApp's darker teal-green
  /// because `#25D366` is ~1.9:1 on paper (icons need 3:1).
  static Color whatsApp(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0xFF25D366)
      : const Color(0xFF128C7E);
}
