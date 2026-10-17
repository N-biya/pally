import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';

/// A labelled shortcut on a placeholder screen.
typedef PlaceholderLink = ({
  String Function(AppLocalizations l10n) label,
  String path,
});

/// Temporary screen for routes whose feature ticket hasn't landed yet.
/// Shows the matched path so navigation can be checked by eye.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key, this.links = const []});

  /// Optional shortcuts (used by the More tab).
  final List<PlaceholderLink> links;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final uri = GoRouterState.of(context).uri.toString();
    return Scaffold(
      appBar: AppBar(title: Text(uri)),
      body: ListView(
        children: [
          for (final link in links)
            ListTile(
              title: Text(link.label(context.l10n)),
              onTap: () => unawaited(context.push(link.path)),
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
