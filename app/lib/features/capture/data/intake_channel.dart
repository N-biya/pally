import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A file the Android side validated and copied into `cache/capture/`.
typedef SharedFile = ({
  String path,
  String mime,

  /// `audio` or `image`.
  String kind,
  int bytes,
  int? durationMs,
});

/// One share: texts (joined later) and files; `rejected` counts files the
/// platform refused (wrong type, too big, too long).
typedef SharedPayload = ({
  List<String> texts,
  List<SharedFile> files,
  int rejected,
});

/// How starting a recording went.
enum RecordStart { started, denied, failed }

/// The `parchi/intake` platform channel (CAP-01): shares that started or
/// reached the app, the system audio picker and in-app recording (CAP-05).
abstract interface class IntakeChannel {
  /// The share that cold-started the app, once; then null.
  Future<SharedPayload?> initialShare();

  /// Shares arriving while the app runs (warm start).
  Stream<SharedPayload> get shares;

  /// Opens the system picker; null when the user backs out or the file
  /// isn't an allowed audio.
  Future<SharedFile?> pickAudio();

  /// Starts recording a voice note (asks for the microphone first).
  Future<RecordStart> startRecording();

  /// Current loudness, 0–1, for the level meter.
  Future<double> recordingLevel();

  /// Finishes the recording; null if it failed or was under a second.
  Future<SharedFile?> stopRecording();

  /// Stops and deletes an unfinished recording.
  Future<void> cancelRecording();
}

class MethodChannelIntake implements IntakeChannel {
  MethodChannelIntake([MethodChannel? channel])
    : _channel = channel ?? const MethodChannel('parchi/intake') {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'share') {
        final p = parsePayload(call.arguments);
        if (p != null) _shares.add(p);
      }
    });
  }

  final MethodChannel _channel;
  final _shares = StreamController<SharedPayload>.broadcast();

  @override
  Stream<SharedPayload> get shares => _shares.stream;

  @override
  Future<SharedPayload?> initialShare() async {
    try {
      return parsePayload(await _channel.invokeMethod<Object?>('initialShare'));
    } on MissingPluginException {
      return null; // not Android (tests, desktop)
    }
  }

  @override
  Future<SharedFile?> pickAudio() async =>
      parseFile(await _channel.invokeMethod<Object?>('pickAudio'));

  @override
  Future<RecordStart> startRecording() async =>
      switch (await _channel.invokeMethod<String>('recordStart')) {
        'started' => RecordStart.started,
        'denied' => RecordStart.denied,
        _ => RecordStart.failed,
      };

  @override
  Future<double> recordingLevel() async =>
      ((await _channel.invokeMethod<int>('recordLevel')) ?? 0) / 32767;

  @override
  Future<SharedFile?> stopRecording() async =>
      parseFile(await _channel.invokeMethod<Object?>('recordStop'));

  @override
  Future<void> cancelRecording() => _channel.invokeMethod<void>('recordCancel');
}

/// Defensive decoding of the platform map; anything malformed is dropped.
/// Longest shared text kept (SEC-02 fuzzing). A WhatsApp order is far
/// shorter; anything bigger is cut, not stored whole in a draft.
const int maxSharedTextChars = 20000;

/// At most this many texts from one share.
const int maxSharedTexts = 20;

SharedPayload? parsePayload(Object? raw) {
  if (raw is! Map) return null;
  final texts = raw['texts'];
  final files = raw['files'];
  return (
    texts: [
      if (texts is List)
        for (final t in texts.take(maxSharedTexts))
          if (t is String && t.trim().isNotEmpty)
            t.length > maxSharedTextChars
                ? t.substring(0, maxSharedTextChars)
                : t,
    ],
    files: [
      if (files is List)
        for (final f in files) ?parseFile(f),
    ],
    rejected: raw['rejected'] is int ? raw['rejected'] as int : 0,
  );
}

SharedFile? parseFile(Object? f) {
  if (f is! Map) return null;
  final path = f['path'];
  final mime = f['mime'];
  final kind = f['kind'];
  final bytes = f['bytes'];
  if (path is! String || mime is! String || kind is! String || bytes is! int) {
    return null;
  }
  final d = f['durationMs'];
  return (
    path: path,
    mime: mime,
    kind: kind,
    bytes: bytes,
    durationMs: d is int ? d : null,
  );
}

final intakeChannelProvider = Provider<IntakeChannel>(
  (ref) => MethodChannelIntake(),
);
