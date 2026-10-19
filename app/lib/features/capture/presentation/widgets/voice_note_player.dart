import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// What the player needs from an audio backend (just_audio in the app,
/// a fake in tests).
abstract class VoiceAudio {
  Future<Duration?> load(String path);
  Stream<Duration> get position;
  Stream<bool> get playing;
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration to);
  Future<void> dispose();
}

class _JustAudio implements VoiceAudio {
  final _p = AudioPlayer();

  @override
  Future<Duration?> load(String path) => _p.setFilePath(path);
  @override
  Stream<Duration> get position => _p.positionStream;
  @override
  Stream<bool> get playing => _p.playingStream;
  @override
  Future<void> play() async {
    // Restart at the end instead of doing nothing.
    if (_p.processingState == ProcessingState.completed) {
      await _p.seek(Duration.zero);
    }
    unawaited(_p.play());
  }

  @override
  Future<void> pause() => _p.pause();
  @override
  Future<void> seek(Duration to) => _p.seek(to);
  @override
  Future<void> dispose() => _p.dispose();
}

final voiceAudioProvider = Provider<VoiceAudio Function()>(
  (ref) => _JustAudio.new,
);

/// Play / pause / seek for a local voice note (CAP-07). Renders nothing
/// once the file is gone (deleted after save or discard, SEC §9).
class VoiceNotePlayer extends ConsumerStatefulWidget {
  const VoiceNotePlayer({required this.path, super.key});

  final String path;

  @override
  ConsumerState<VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends ConsumerState<VoiceNotePlayer> {
  late final VoiceAudio _audio = ref.read(voiceAudioProvider)();
  Duration? _total;
  Duration _pos = Duration.zero;
  bool _playing = false;
  bool _failed = false;
  final _subs = <StreamSubscription<Object?>>[];

  @override
  void initState() {
    super.initState();
    _subs
      ..add(_audio.position.listen((p) => setState(() => _pos = p)))
      ..add(_audio.playing.listen((p) => setState(() => _playing = p)));
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final d = await _audio.load(widget.path);
      if (mounted) setState(() => _total = d);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    unawaited(_audio.dispose());
    super.dispose();
  }

  static String _clock(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    if (_failed || !File(widget.path).existsSync()) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final total = _total ?? Duration.zero;
    final max = total.inMilliseconds.toDouble();
    final value = _pos.inMilliseconds.clamp(0, max).toDouble();
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpace.s8,
        vertical: AppSpace.s4,
      ),
      decoration: BoxDecoration(
        color: context.tokens.paperSunken,
        borderRadius: BorderRadius.circular(AppRadius.slip),
      ),
      // Time runs left to right in Urdu too, like any audio player.
      child: Ltr(
        child: Row(
          children: [
            IconButton(
              tooltip: _playing ? l10n.voicePause : l10n.voicePlay,
              icon: Icon(
                _playing ? PhosphorIconsFill.pause : PhosphorIconsFill.play,
              ),
              onPressed: () =>
                  unawaited(_playing ? _audio.pause() : _audio.play()),
            ),
            Expanded(
              child: Slider(
                value: max == 0 ? 0 : value,
                max: max == 0 ? 1 : max,
                onChanged: max == 0
                    ? null
                    : (v) => unawaited(
                        _audio.seek(Duration(milliseconds: v.round())),
                      ),
              ),
            ),
            Text(
              '${_clock(_pos)} / ${_clock(total)}',
              style: context.type.numS,
            ),
          ],
        ),
      ),
    );
  }
}
