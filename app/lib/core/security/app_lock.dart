import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Biometric or device-credential check (SEC §7). An interface so tests can
/// fake the system prompt.
abstract interface class DeviceAuth {
  /// Whether the phone has a fingerprint, face or screen lock set up.
  Future<bool> isAvailable();

  /// Shows the system prompt; true when the seller passed it.
  Future<bool> authenticate(String reason);
}

class LocalDeviceAuth implements DeviceAuth {
  LocalDeviceAuth([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    try {
      return await _auth.isDeviceSupported();
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException {
      return false;
    }
  }
}

final deviceAuthProvider = Provider<DeviceAuth>((ref) => LocalDeviceAuth());

/// The two device-local security switches (SET-05, PRD SET-6). Kept on the
/// phone, not synced: a lock belongs to a device, not a business.
class SecuritySettings {
  const SecuritySettings({this.appLock = false, this.screenPrivacy = false});

  final bool appLock;

  /// FLAG_SECURE: hide content in recents and block screenshots. Default off
  /// because sellers share screenshots of prep lists (SEC §7).
  final bool screenPrivacy;
}

class SecuritySettingsController extends Notifier<SecuritySettings> {
  static const lockKey = 'security.appLock';
  static const privacyKey = 'security.screenPrivacy';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  SecuritySettings build() => SecuritySettings(
    appLock: _prefs.getBool(lockKey) ?? false,
    screenPrivacy: _prefs.getBool(privacyKey) ?? false,
  );

  Future<void> setAppLock({required bool on}) async {
    state = SecuritySettings(appLock: on, screenPrivacy: state.screenPrivacy);
    await _prefs.setBool(lockKey, on);
  }

  Future<void> setScreenPrivacy({required bool on}) async {
    state = SecuritySettings(appLock: state.appLock, screenPrivacy: on);
    await _prefs.setBool(privacyKey, on);
  }
}

final securitySettingsProvider =
    NotifierProvider<SecuritySettingsController, SecuritySettings>(
      SecuritySettingsController.new,
    );

/// Time in the background after which the lock comes back (SEC §7).
const appLockTimeout = Duration(minutes: 5);

/// Whether the lock screen is showing. Locked on open when the lock is on,
/// and again on resume after [appLockTimeout] in the background.
class AppLockController extends Notifier<bool> {
  AppLockController({DateTime Function()? clock}) : _clock = clock;

  final DateTime Function()? _clock;
  DateTime? _backgroundedAt;

  DateTime _now() => _clock?.call() ?? DateTime.now();

  @override
  bool build() {
    final listener = AppLifecycleListener(
      onHide: () => _backgroundedAt ??= _now(),
      onShow: _onShow,
    );
    ref
      ..onDispose(listener.dispose)
      // Turning the lock off in settings unlocks at once.
      ..listen(securitySettingsProvider, (_, next) {
        if (!next.appLock) state = false;
      });
    return ref.read(securitySettingsProvider).appLock;
  }

  void _onShow() {
    final since = _backgroundedAt;
    _backgroundedAt = null;
    if (since == null || !ref.read(securitySettingsProvider).appLock) return;
    if (_now().difference(since) >= appLockTimeout) state = true;
  }

  /// Shows the system prompt and unlocks on success. If the phone no longer
  /// has any screen lock, the app lock can't be passed, so it is turned off
  /// rather than locking the seller out of their orders.
  Future<bool> unlock(String reason) async {
    final auth = ref.read(deviceAuthProvider);
    if (!await auth.isAvailable()) {
      await ref.read(securitySettingsProvider.notifier).setAppLock(on: false);
      state = false;
      return true;
    }
    final ok = await auth.authenticate(reason);
    if (ok) state = false;
    return ok;
  }
}

final appLockProvider = NotifierProvider<AppLockController, bool>(
  AppLockController.new,
);

/// Applies FLAG_SECURE whenever the seller's toggle is on or the lock screen
/// is showing — the lock screen is always secure (SEC §7).
final windowSecureProvider = Provider<void>((ref) {
  final secure =
      ref.watch(securitySettingsProvider).screenPrivacy ||
      ref.watch(appLockProvider);
  unawaited(_setSecure(secure));
});

const _window = MethodChannel('parchi/window');

Future<void> _setSecure(bool secure) async {
  try {
    await _window.invokeMethod<void>('setSecure', secure);
  } on MissingPluginException {
    // Not Android (tests, desktop).
  }
}
