import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Which app customer messages open in (PRD SET-3, MSG-4).
enum WhatsAppApp {
  whatsapp('com.whatsapp'),
  business('com.whatsapp.w4b')
  ;

  const WhatsAppApp(this.package);

  /// The app's Android package.
  final String package;
}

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

/// The WhatsApp apps installed on this phone, asked of Android each time
/// the WhatsApp settings open. Off Android (tests) nothing is installed.
final FutureProvider<Set<WhatsAppApp>> installedWhatsAppsProvider =
    FutureProvider.autoDispose<Set<WhatsAppApp>>(
      (ref) async {
        try {
          final found =
              await const MethodChannel(
                'parchi/intake',
              ).invokeListMethod<String>('installedApps', {
                'packages': [for (final a in WhatsAppApp.values) a.package],
              }) ??
              const [];
          return {
            for (final a in WhatsAppApp.values)
              if (found.contains(a.package)) a,
          };
        } on MissingPluginException {
          return const {};
        }
      },
    );
