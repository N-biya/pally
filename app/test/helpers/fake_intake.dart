import 'dart:async';

import 'package:parchi/features/capture/data/intake_channel.dart';

/// Scriptable `parchi/intake` channel for tests.
class FakeIntake implements IntakeChannel {
  FakeIntake({
    this.initial,
    this.picked,
    this.start = RecordStart.started,
    this.recorded,
  });

  final SharedPayload? initial;
  final SharedFile? picked;
  RecordStart start;
  SharedFile? recorded;
  final controller = StreamController<SharedPayload>.broadcast();
  final calls = <String>[];

  @override
  Future<SharedPayload?> initialShare() async => initial;
  @override
  Stream<SharedPayload> get shares => controller.stream;
  @override
  Future<SharedFile?> pickAudio() async {
    calls.add('pick');
    return picked;
  }

  @override
  Future<RecordStart> startRecording() async {
    calls.add('start');
    return start;
  }

  @override
  Future<double> recordingLevel() async => 0.5;
  @override
  Future<SharedFile?> stopRecording() async {
    calls.add('stop');
    return recorded;
  }

  @override
  Future<void> cancelRecording() async => calls.add('cancel');
}
