import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/features/capture/data/intake_channel.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// What the recorder sheet ended with: a recording, or "pick a file".
typedef RecordResult = ({SharedFile? file, bool pickFile});

/// Longest voice note (matches the share and server limits).
const maxRecording = Duration(minutes: 3);

enum _Phase { starting, recording, finishing, denied, failed, tooShort }

/// Records a voice order in the app (CAP-05): starts at once, shows time
/// and a level meter, stops on Done or at [maxRecording]. Leaving any other
/// way deletes the recording.
class RecordVoiceSheet extends ConsumerStatefulWidget {
  const RecordVoiceSheet({super.key});

  static Future<RecordResult?> show(BuildContext context) =>
      showModalBottomSheet<RecordResult>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        builder: (_) => const RecordVoiceSheet(),
      );

  @override
  ConsumerState<RecordVoiceSheet> createState() => _RecordVoiceSheetState();
}

class _RecordVoiceSheetState extends ConsumerState<RecordVoiceSheet> {
  late final IntakeChannel _channel = ref.read(intakeChannelProvider);
  final _clock = Stopwatch();
  Timer? _tick;
  _Phase _phase = _Phase.starting;
  double _level = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    setState(() => _phase = _Phase.starting);
    final started = await _channel.startRecording();
    if (!mounted) {
      if (started == RecordStart.started) unawaited(_channel.cancelRecording());
      return;
    }
    if (started != RecordStart.started) {
      setState(
        () => _phase = started == RecordStart.denied
            ? _Phase.denied
            : _Phase.failed,
      );
      return;
    }
    _clock
      ..reset()
      ..start();
    setState(() => _phase = _Phase.recording);
    _tick = Timer.periodic(const Duration(milliseconds: 150), (_) async {
      if (_clock.elapsed >= maxRecording) return unawaited(_done());
      final level = await _channel.recordingLevel();
      if (mounted && _phase == _Phase.recording) {
        setState(() => _level = level.clamp(0, 1));
      }
    });
  }

  void _stopTicking() {
    _tick?.cancel();
    _clock.stop();
  }

  Future<void> _done() async {
    if (_phase != _Phase.recording) return;
    _stopTicking();
    setState(() => _phase = _Phase.finishing);
    final file = await _channel.stopRecording();
    if (!mounted) return;
    if (file == null) {
      setState(() => _phase = _Phase.tooShort);
      return;
    }
    Navigator.of(context).pop<RecordResult>((file: file, pickFile: false));
  }

  void _leave({bool pickFile = false}) {
    if (_phase == _Phase.recording) {
      _stopTicking();
      unawaited(_channel.cancelRecording());
    }
    _phase = _Phase.finishing;
    Navigator.of(context).pop<RecordResult>((file: null, pickFile: pickFile));
  }

  @override
  void dispose() {
    if (_phase == _Phase.recording) unawaited(_channel.cancelRecording());
    _tick?.cancel();
    super.dispose();
  }

  static String _mmss(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    final type = context.type;
    final recording = _phase == _Phase.recording;
    final problem = switch (_phase) {
      _Phase.denied => l10n.recordDenied,
      _Phase.failed => l10n.recordFailed,
      _Phase.tooShort => l10n.recordTooShort,
      _ => null,
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.all(AppSpace.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.recordTitle, style: type.titleL),
              const SizedBox(height: AppSpace.s8),
              Text(
                problem ?? l10n.recordHint,
                style: type.bodyM.copyWith(
                  color: problem == null ? t.inkMuted : t.danger,
                ),
              ),
              const SizedBox(height: AppSpace.s24),
              Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 72 + 40 * (recording ? _level : 0),
                  height: 72 + 40 * (recording ? _level : 0),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: recording ? t.dangerSoft : t.paperSunken,
                  ),
                  child: Icon(
                    PhosphorIconsFill.microphone,
                    size: 36,
                    color: recording ? t.danger : t.inkFaint,
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.s16),
              Center(
                child: Ltr(
                  child: Text(
                    '${_mmss(_clock.elapsed)} / ${_mmss(maxRecording)}',
                    style: type.numM,
                  ),
                ),
              ),
              if (recording)
                Center(
                  child: Text(
                    l10n.recordListening,
                    style: type.caption.copyWith(color: t.inkMuted),
                  ),
                ),
              const SizedBox(height: AppSpace.s24),
              if (problem == null)
                FilledButton.icon(
                  onPressed: recording ? () => unawaited(_done()) : null,
                  icon: const Icon(PhosphorIconsBold.stop),
                  label: Text(l10n.recordDone),
                )
              else if (_phase != _Phase.denied)
                FilledButton.icon(
                  onPressed: () => unawaited(_start()),
                  icon: const Icon(PhosphorIconsBold.microphone),
                  label: Text(l10n.recordAgain),
                ),
              const SizedBox(height: AppSpace.s8),
              OutlinedButton(
                onPressed: _phase == _Phase.finishing ? null : _leave,
                child: Text(
                  problem == null ? l10n.recordCancel : l10n.recordClose,
                ),
              ),
              TextButton(
                onPressed: _phase == _Phase.finishing
                    ? null
                    : () => _leave(pickFile: true),
                child: Text(l10n.recordPickFile),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
