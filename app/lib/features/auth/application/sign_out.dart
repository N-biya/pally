import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/auth/secure_auth_storage.dart';
import 'package:parchi/core/data/capture_files.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/features/auth/data/auth_repository.dart';

/// Sign out and leave nothing behind on the phone (SEC §2, AUTH-05):
/// encrypted DB + key, scheduled reminders, capture files, image cache,
/// PKCE data and the Supabase session.
///
/// Each step is injectable for tests. Local cleanup runs even if a step
/// fails, and the session is always cleared last so the router only
/// leaves the app once the data is gone.
class SignOutService {
  SignOutService(
    Ref ref, {
    Future<void> Function()? cancelNotifications,
    Future<void> Function()? deleteCaptureFiles,
    Future<void> Function()? clearPkce,
    Future<void> Function()? signOutGoogle,
  }) : _ref = ref,
       _cancelNotifications =
           cancelNotifications ??
           (() => FlutterLocalNotificationsPlugin().cancelAll()),
       _deleteCaptureFiles = deleteCaptureFiles ?? CaptureFiles.deleteAll,
       _clearPkce = clearPkce ?? const SecurePkceStorage().clear,
       _signOutGoogle =
           signOutGoogle ??
           (() => ref.read(googleIdTokenSourceProvider).signOut());

  final Ref _ref;
  final Future<void> Function() _cancelNotifications;
  final Future<void> Function() _deleteCaptureFiles;
  final Future<void> Function() _clearPkce;
  final Future<void> Function() _signOutGoogle;

  Future<void> signOut() async {
    // Best-effort steps: one failing must not stop the rest.
    for (final step in [
      _cancelNotifications,
      _deleteCaptureFiles,
      _clearPkce,
      _signOutGoogle,
    ]) {
      try {
        await step();
      } on Object {
        // Ignored on purpose; never log details (may include paths/emails).
      }
    }
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();

    await _ref.read(appDatabaseProvider.notifier).wipeAndReopen();
    _ref.read(currentBusinessIdProvider.notifier).set(null);

    // Local scope: works offline and removes the stored session; the auth
    // event moves the router to sign-in.
    await _ref.read(authRepositoryProvider).signOut();
  }
}

final signOutServiceProvider = Provider<SignOutService>(SignOutService.new);
