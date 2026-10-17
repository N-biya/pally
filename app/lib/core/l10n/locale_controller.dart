import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App language choice (PRD SET-1).
enum AppLanguage {
  /// Follow the phone; unsupported phone languages fall back to English.
  system(null),
  english(Locale('en')),
  urdu(Locale('ur'))
  ;

  const AppLanguage(this.locale);

  /// Passed to `MaterialApp.locale`; null means use the phone's locale.
  final Locale? locale;
}

/// Language setting, persisted on this device. Changing it rebuilds the app
/// immediately, including text direction (Urdu is RTL).
class LocaleController extends Notifier<AppLanguage> {
  static const key = 'app.language';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  AppLanguage build() {
    final saved = _prefs.getString(key);
    return AppLanguage.values.where((l) => l.name == saved).firstOrNull ??
        AppLanguage.system;
  }

  Future<void> set(AppLanguage language) async {
    state = language;
    await _prefs.setString(key, language.name);
  }
}

final localeControllerProvider =
    NotifierProvider<LocaleController, AppLanguage>(LocaleController.new);
