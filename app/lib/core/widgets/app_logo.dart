import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';

/// The Pally logo (REL-01), from `assets/brand/pally_logo.png` — rebuilt with
/// `tools/make_icons.py` whenever the logo changes. Full colour on every
/// theme: it is the brand mark, not a themed illustration.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 96});

  static const asset = 'assets/brand/pally_logo.png';

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    asset,
    width: size,
    height: size,
    fit: BoxFit.contain,
    semanticLabel: context.l10n.appTitle,
  );
}
