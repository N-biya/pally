import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Temporary screen for routes whose feature ticket hasn't landed yet.
/// Shows the matched path so navigation can be checked by eye.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key, this.links = const {}});

  /// Optional label → path shortcuts (used by the More tab).
  final Map<String, String> links;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final uri = GoRouterState.of(context).uri.toString();
    return Scaffold(
      appBar: AppBar(title: Text(uri)),
      body: ListView(
        children: [
          for (final MapEntry(key: label, value: path) in links.entries)
            ListTile(
              title: Text(label),
              onTap: () => unawaited(context.push(path)),
            ),
          if (links.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(uri, style: theme.textTheme.bodyLarge),
            ),
        ],
      ),
    );
  }
}
