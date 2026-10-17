import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/dev/gallery_screen.dart';

/// Debug-only developer tools (FE §10). Labels here are English literals,
/// not ARB strings: none of this ships, since [kDebugMode] is a compile-time
/// constant and release builds tree-shake it away.
abstract final class DevRoutes {
  static const gallery = '/dev/gallery';

  /// Routes to register; empty unless [enabled] (defaults to debug builds).
  static List<RouteBase> routes({bool enabled = kDebugMode}) => [
    if (enabled)
      GoRoute(path: gallery, builder: (_, _) => const GalleryScreen()),
  ];
}
