import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/theme/theme_controller.dart';

/// `businesses.settings.theme` (ARCH §4.3).
const businessThemeKey = 'theme';

/// Applies [next] at once and saves it to the business (SET-03).
Future<void> chooseTheme(WidgetRef ref, ThemeSettings next) async {
  await ref.read(themeControllerProvider.notifier).apply(next);
  // The calling screen watches currentBusinessProvider, so it's loaded.
  final business = ref.read(currentBusinessProvider).value;
  if (business == null) return;
  await ref.read(businessRepositoryProvider).updateSettings(business, {
    businessThemeKey: themeToSetting(next),
  });
}

/// Adopts the synced business theme on a device that has never chosen one;
/// a choice made on this device wins.
final themeAdoptionProvider = Provider<void>((ref) {
  ref.listen(currentBusinessProvider, (_, next) {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.containsKey(ThemeController.presetKey) ||
        prefs.containsKey(ThemeController.modeKey)) {
      return;
    }
    final synced = themeFromSetting(next.value?.settings[businessThemeKey]);
    if (synced != null) {
      unawaited(ref.read(themeControllerProvider.notifier).apply(synced));
    }
  }, fireImmediately: true);
});
