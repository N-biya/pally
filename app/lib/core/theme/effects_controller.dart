import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// In-app "Reduce motion & effects" (FE §2.5, §2.8), persisted on this
/// device. The Settings screen (SET tickets) exposes the toggle.
class ReduceEffectsController extends Notifier<bool> {
  static const key = 'ui.reduceEffects';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  bool build() => _prefs.getBool(key) ?? false;

  Future<void> set({required bool reduce}) async {
    state = reduce;
    await _prefs.setBool(key, reduce);
  }
}

final reduceEffectsProvider = NotifierProvider<ReduceEffectsController, bool>(
  ReduceEffectsController.new,
);

/// Settings → Appearance "Paper texture" (FE §5.18), on by default.
class PaperTextureController extends Notifier<bool> {
  static const key = 'ui.paperTexture';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  bool build() => _prefs.getBool(key) ?? true;

  Future<void> set({required bool on}) async {
    state = on;
    await _prefs.setBool(key, on);
  }
}

final paperTextureProvider = NotifierProvider<PaperTextureController, bool>(
  PaperTextureController.new,
);
