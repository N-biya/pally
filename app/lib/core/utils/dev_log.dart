import 'package:flutter/foundation.dart';

/// Debug-only diagnostics (SEC-01): compiled out of release builds, so
/// nothing reaches logcat. Pass error *types* only — never message text,
/// names, phones or addresses (SEC §5).
void devLog(String message) {
  if (kDebugMode) debugPrint(message);
}
