import 'package:flutter/material.dart';

void main() => runApp(const ParchiApp());

/// Placeholder shell for SETUP-01.
///
/// Theme tokens land in DS-01, localized strings in DS-05 and the real router
/// in SETUP-05. Until then this screen only proves the Android toolchain
/// builds and runs. It uses `Theme.of(context)` rather than `Colors.*` or hex
/// literals so it already satisfies the project UI rules.
class ParchiApp extends StatelessWidget {
  const ParchiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(title: 'Parchi', home: _ScaffoldPlaceholder());
  }
}

class _ScaffoldPlaceholder extends StatelessWidget {
  const _ScaffoldPlaceholder();

  // TODO(DS-05): replace with l10n strings once ARB files exist.
  static const _wordmark = 'Parchi';
  static const _tagline = 'WhatsApp orders, sorted.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_wordmark, style: theme.textTheme.displaySmall),
            const SizedBox(height: 8),
            Text(
              _tagline,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
