import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/l10n/locale_controller.dart';

/// `businesses.settings.locale` (ARCH §4.3): `en`, `ur`, or absent for the
/// phone's language.
const businessLocaleKey = 'locale';

AppLanguage? languageFromSetting(Object? v) => switch (v) {
  'en' => AppLanguage.english,
  'ur' => AppLanguage.urdu,
  'system' => AppLanguage.system,
  _ => null,
};

/// Sets the language on this device at once and saves it to the business
/// so other devices pick it up (SET-02).
Future<void> chooseLanguage(WidgetRef ref, AppLanguage language) async {
  await ref.read(localeControllerProvider.notifier).set(language);
  // The calling screen watches currentBusinessProvider, so it's loaded.
  final business = ref.read(currentBusinessProvider).value;
  if (business == null) return;
  await ref.read(businessRepositoryProvider).updateSettings(business, {
    businessLocaleKey: language.locale?.languageCode ?? 'system',
  });
}

/// Adopts the synced business language on a device that has never chosen
/// one; a choice made on this device always wins (local override).
final languageAdoptionProvider = Provider<void>((ref) {
  ref.listen(currentBusinessProvider, (_, next) {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.containsKey(LocaleController.key)) return;
    final synced = languageFromSetting(
      next.value?.settings[businessLocaleKey],
    );
    if (synced != null) {
      unawaited(ref.read(localeControllerProvider.notifier).set(synced));
    }
  }, fireImmediately: true);
});
