import 'dart:convert';
import 'dart:io';

import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/generated/app_localizations.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/data/parse_client.dart';
import 'package:parchi/features/capture/domain/preprocess.dart';

/// Error codes stored on failed drafts. Server codes pass through
/// (`quota_exceeded`, `ai_failed`…); these are the app's own.
abstract final class DraftError {
  static const waking = 'waking';
  static const audioMissing = 'audio_missing';
  static const empty = 'empty';
}

/// Moves a draft through `queued → parsing → ready_for_review | failed`
/// (CAP-03, ARCH §6.7). Offline puts it back to `queued`; `ai_busy` backs
/// off up to 3 retries; a timeout ("server waking up") retries once after
/// 20 s. Images aren't parsed (payment OCR is on device).
class DraftProcessor {
  DraftProcessor({
    required this.drafts,
    required this.client,
    required this.aiEnabled,
    Future<void> Function(Duration)? sleep,
    DateTime Function()? clock,
  }) : _sleep = sleep ?? Future<void>.delayed,
       _clock = clock ?? DateTime.now;

  final CaptureDraftRepository drafts;
  final ParseClient client;
  final bool Function() aiEnabled;
  final Future<void> Function(Duration) _sleep;
  final DateTime Function() _clock;

  static const maxBusyRetries = 3;
  static const wakeWait = Duration(seconds: 20);

  /// Processes one draft; returns its new status.
  Future<CaptureDraftStatus?> process(String id) async {
    final d = await drafts.get(id);
    if (d == null) return null;
    final parseable =
        d.status == CaptureDraftStatus.queued ||
        d.status == CaptureDraftStatus.failed;
    // AI reading off: the review screen opens the manual form instead.
    if (!parseable || !aiEnabled() || d.inputType == CaptureInputType.image) {
      return d.status;
    }

    await drafts.setStatus(id, CaptureDraftStatus.parsing);
    final Map<String, Object?> body;
    try {
      body = await _body(d);
    } on _DraftProblem catch (p) {
      return _fail(id, p.code);
    }

    var busyRetries = 0;
    var woke = false;
    while (true) {
      switch (await client(body)) {
        case ParseOk(:final result):
          await drafts.setStatus(
            id,
            CaptureDraftStatus.readyForReview,
            parseResultJson: jsonEncode(result),
          );
          return CaptureDraftStatus.readyForReview;
        case ParseOffline():
          await drafts.setStatus(id, CaptureDraftStatus.queued);
          return CaptureDraftStatus.queued;
        case ParseTimedOut():
          if (woke) return _fail(id, DraftError.waking);
          woke = true;
          await _sleep(wakeWait);
        case ParseFailed(code: 'ai_busy', :final retryAfter):
          if (busyRetries == maxBusyRetries) return _fail(id, 'ai_busy');
          busyRetries++;
          await _sleep(retryAfter ?? Duration(seconds: 2 << busyRetries));
        case ParseFailed(:final code):
          return _fail(id, code);
      }
    }
  }

  /// Every queued draft, oldest first; stops when offline.
  Future<void> runQueue() async {
    for (final d in await drafts.queued()) {
      if (await process(d.id) == CaptureDraftStatus.queued) return;
    }
  }

  Future<CaptureDraftStatus> _fail(String id, String code) async {
    await drafts.setStatus(id, CaptureDraftStatus.failed, error: code);
    return CaptureDraftStatus.failed;
  }

  Future<Map<String, Object?>> _body(CaptureDraftRow d) async {
    final base = <String, Object?>{
      'draftId': d.id,
      // A hint only; the server uses its own Karachi date.
      'clientToday': karachiDay(_clock()).toIso8601String().substring(0, 10),
    };
    if (d.inputType == CaptureInputType.audio) {
      final f = File(d.audioPath ?? '');
      if (!f.existsSync()) throw const _DraftProblem(DraftError.audioMissing);
      return {
        ...base,
        'inputType': 'audio',
        'audioBase64': base64Encode(await f.readAsBytes()),
        'audioMimeType': audioMimeFor(f.path),
      };
    }
    final p = preprocess(d.body ?? '');
    if (p.text.trim().isEmpty) throw const _DraftProblem(DraftError.empty);
    return {
      ...base,
      'inputType': 'text',
      'text': p.text,
      'customerNameHint': ?p.nameHint,
    };
  }
}

class _DraftProblem implements Exception {
  const _DraftProblem(this.code);
  final String code;
}

/// MIME from the extension the platform gave the cached copy.
String audioMimeFor(String path) => switch (path.split('.').last) {
  'ogg' => 'audio/ogg',
  'mp3' => 'audio/mpeg',
  'm4a' => 'audio/mp4',
  'wav' => 'audio/wav',
  'aac' => 'audio/aac',
  _ => 'audio/ogg',
};

/// User-facing message for a failed draft's code (ARCH §6.7, FE §9).
String draftErrorMessage(String? code, AppLocalizations l10n) => switch (code) {
  'quota_exceeded' => l10n.draftErrQuota,
  'ai_busy' => l10n.draftErrBusy,
  DraftError.waking => l10n.draftErrWaking,
  DraftError.audioMissing => l10n.draftErrAudioMissing,
  'payload_too_large' || 'unsupported_media' => l10n.draftErrTooBig,
  'unauthorized' || 'no_business' => l10n.draftErrSignIn,
  _ => l10n.draftErrRead,
};
