import 'package:flutter/widgets.dart';
import 'package:parchi/core/l10n/generated/app_localizations.dart';

export 'package:parchi/core/l10n/generated/app_localizations.dart';

extension L10nX on BuildContext {
  /// Localized strings for the current locale (`l10n/app_*.arb`).
  AppLocalizations get l10n => AppLocalizations.of(this);
}
