import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/features/capture/presentation/widgets/voice_note_player.dart';

import '../../helpers/pump_widget.dart';

class _FakeAudio implements VoiceAudio {
  final calls = <String>[];
  final _pos = StreamController<Duration>.broadcast();
  final _playing = StreamController<bool>.broadcast();

  @override
  Future<Duration?> load(String path) async {
    calls.add('load');
    return const Duration(seconds: 42);
  }

  @override
  Stream<Duration> get position => _pos.stream;
  @override
  Stream<bool> get playing => _playing.stream;
  @override
  Future<void> play() async {
    calls.add('play');
    _playing.add(true);
    _pos.add(const Duration(seconds: 5));
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    _playing.add(false);
  }

  @override
  Future<void> seek(Duration to) async => calls.add('seek ${to.inSeconds}');
  @override
  Future<void> dispose() async => calls.add('dispose');
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('voice'));
  tearDown(() => dir.deleteSync(recursive: true));

  testWidgets('play, pause and seek a local voice note', (tester) async {
    final file = File('${dir.path}/n.ogg')..writeAsBytesSync([1]);
    final audio = _FakeAudio();
    await pumpRouted(
      tester,
      Scaffold(body: VoiceNotePlayer(path: file.path)),
      overrides: [voiceAudioProvider.overrideWithValue(() => audio)],
    );
    await tester.pumpAndSettle();
    expect(find.text('0:00 / 0:42'), findsOneWidget);

    await tester.tap(find.byTooltip('Play voice note'));
    await tester.pumpAndSettle();
    expect(find.text('0:05 / 0:42'), findsOneWidget);
    expect(find.byTooltip('Pause'), findsOneWidget);

    await tester.tap(find.byTooltip('Pause'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Slider)); // middle of the bar
    await tester.pumpAndSettle();
    expect(audio.calls, ['load', 'play', 'pause', 'seek 21']);
  });

  testWidgets('nothing when the file is gone', (tester) async {
    final audio = _FakeAudio();
    await pumpRouted(
      tester,
      Scaffold(body: VoiceNotePlayer(path: '${dir.path}/deleted.ogg')),
      overrides: [voiceAudioProvider.overrideWithValue(() => audio)],
    );
    expect(find.byType(Slider), findsNothing);
  });
}
