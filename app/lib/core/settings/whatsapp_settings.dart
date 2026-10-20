import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Which app customer messages open in (PRD SET-3, MSG-4).
enum WhatsAppApp { whatsapp, business }

/// Device-local: which WhatsApp is installed is a property of the phone.
/// The picker lives in Settings → WhatsApp (SET-04).
class WhatsAppAppSetting extends Notifier<WhatsAppApp> {
  static const key = 'whatsapp.app';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  WhatsAppApp build() => _prefs.getString(key) == WhatsAppApp.business.name
      ? WhatsAppApp.business
      : WhatsAppApp.whatsapp;

  Future<void> set(WhatsAppApp app) async {
    state = app;
    await _prefs.setString(key, app.name);
  }
}

final whatsAppAppProvider = NotifierProvider<WhatsAppAppSetting, WhatsAppApp>(
  WhatsAppAppSetting.new,
);
