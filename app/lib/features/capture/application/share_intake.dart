import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/app_router.dart';
import 'package:parchi/core/router/root_messenger.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/data/intake_channel.dart';

/// Limits re-checked in Dart after the platform (SEC §7, defence in depth).
abstract final class IntakeLimits {
  static const int audioBytes = 5 * 1024 * 1024;
  static const int audioMs = 3 * 60 * 1000;
  static const int imageBytes = 15 * 1024 * 1024;
}

/// Where a handled share should take the seller.
sealed class IntakeOutcome {
  const IntakeOutcome({this.rejected = 0});

  /// Files dropped for type/size/length; the UI says so.
  final int rejected;
}

class OpenReview extends IntakeOutcome {
  const OpenReview(this.draftId, {super.rejected});
  final String draftId;
}

/// Several drafts at once: the queue lists them.
class OpenQueue extends IntakeOutcome {
  const OpenQueue({super.rejected});
}

/// A payment screenshot (payment flow, PAY-04).
class OpenPayment extends IntakeOutcome {
  const OpenPayment(this.imagePath, {super.rejected});
  final String imagePath;
}

class NothingUsable extends IntakeOutcome {
  const NothingUsable({super.rejected});
}

/// Turns a share into capture drafts (CAP-01, ARCH §6.1): all texts →
/// one text draft (joined with newlines), each voice note → an audio
/// draft, a picture → the payment flow. Works signed out: drafts are
/// local, and the router brings the seller back after sign-in.
class ShareIntakeService {
  ShareIntakeService(this.drafts);

  final CaptureDraftRepository drafts;

  static bool audioOk(SharedFile f) =>
      f.kind == 'audio' &&
      f.mime.startsWith('audio/') &&
      f.bytes <= IntakeLimits.audioBytes &&
      (f.durationMs ?? 0) <= IntakeLimits.audioMs;

  static bool imageOk(SharedFile f) =>
      f.kind == 'image' &&
      f.mime.startsWith('image/') &&
      f.bytes <= IntakeLimits.imageBytes;

  /// A voice note picked in the app (CAP-05): same checks as a share.
  Future<IntakeOutcome> handlePicked(SharedFile f) =>
      handle((texts: const [], files: [f], rejected: 0));

  Future<IntakeOutcome> handle(SharedPayload p) async {
    var rejected = p.rejected;
    final ids = <String>[];
    final text = p.texts.map((t) => t.trim()).where((t) => t.isNotEmpty);
    if (text.isNotEmpty) ids.add((await drafts.addText(text.join('\n'))).id);

    String? image;
    for (final f in p.files) {
      if (audioOk(f)) {
        ids.add((await drafts.addAudio(f.path)).id);
      } else if (image == null && imageOk(f)) {
        image = f.path;
      } else {
        rejected++;
        await _delete(f.path);
      }
    }

    if (ids.length == 1) return OpenReview(ids.single, rejected: rejected);
    if (ids.length > 1) {
      // The picture would be lost behind the queue; keep it as a draft.
      if (image != null) await drafts.addImage(image);
      return OpenQueue(rejected: rejected);
    }
    if (image != null) return OpenPayment(image, rejected: rejected);
    return NothingUsable(rejected: rejected);
  }

  static Future<void> _delete(String path) async {
    final f = File(path);
    if (f.existsSync()) await f.delete();
  }
}

/// Route for an outcome; null = stay.
String? routeFor(IntakeOutcome o) => switch (o) {
  OpenReview(:final draftId) => Routes.captureReview(draftId),
  OpenQueue() => Routes.captureQueue,
  OpenPayment(:final imagePath) => Routes.newPaymentFromImage(imagePath),
  NothingUsable() => null,
};

/// Listens for shares for the app's lifetime: the cold-start one first,
/// then warm ones. [onRejected] lets the UI explain dropped files.
class ShareIntake {
  ShareIntake({
    required this.channel,
    required this.handle,
    required this.navigate,
    this.onRejected,
  });

  final IntakeChannel channel;

  /// Usually [ShareIntakeService.handle]; resolved per share so the
  /// database is only touched when something arrives.
  final Future<IntakeOutcome> Function(SharedPayload payload) handle;
  final void Function(String route) navigate;
  final void Function(int count)? onRejected;
  StreamSubscription<SharedPayload>? _sub;

  Future<void> start() async {
    _sub = channel.shares.listen((p) => unawaited(_handle(p)));
    final first = await channel.initialShare();
    if (first != null) await _handle(first);
  }

  Future<void> _handle(SharedPayload p) async {
    final outcome = await handle(p);
    if (outcome.rejected > 0) onRejected?.call(outcome.rejected);
    final route = routeFor(outcome);
    if (route != null) navigate(route);
  }

  Future<void> dispose() async => _sub?.cancel();
}

/// Started by the app root (watching it keeps it alive).
final shareIntakeProvider = Provider<ShareIntake>((ref) {
  final intake = ShareIntake(
    channel: ref.watch(intakeChannelProvider),
    handle: (p) =>
        ShareIntakeService(ref.read(captureDraftRepositoryProvider)).handle(p),
    navigate: (route) => unawaited(ref.read(routerProvider).push(route)),
    onRejected: (count) {
      final messenger = rootMessengerKey.currentState;
      if (messenger == null) return;
      messenger.showSnackBar(
        SnackBar(content: Text(messenger.context.l10n.intakeRejected(count))),
      );
    },
  );
  unawaited(intake.start());
  ref.onDispose(() => unawaited(intake.dispose()));
  return intake;
});
