import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/data/intake_channel.dart';
import 'package:parchi/features/capture/presentation/voice_pick.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/fake_intake.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

class _FakeDrafts extends CaptureDraftRepository {
  _FakeDrafts() : super(inMemoryDatabase());
  final audio = <String>[];

  @override
  Future<CaptureDraftRow> addAudio(String path) async {
    audio.add(path);
    return CaptureDraftRow(
      id: 'r1',
      inputType: CaptureInputType.audio,
      audioPath: path,
      status: CaptureDraftStatus.queued,
      createdAt: t0,
    );
  }
}

const SharedFile _recording = (
  path: '/cache/capture/r.ogg',
  mime: 'audio/ogg',
  kind: 'audio',
  bytes: 30000,
  durationMs: 8000,
);

void main() {
  late _FakeDrafts drafts;
  late FakeIntake intake;

  Future<void> open(WidgetTester tester, FakeIntake channel) async {
    drafts = _FakeDrafts();
    intake = channel;
    late WidgetRef captured;
    late BuildContext ctx;
    await pumpRouted(
      tester,
      Consumer(
        builder: (context, ref, _) {
          captured = ref;
          ctx = context;
          return const Scaffold(body: Text('home'));
        },
      ),
      stubs: ['/capture/review/:id'],
      overrides: [
        ...await appOverrides(),
        captureDraftRepositoryProvider.overrideWithValue(drafts),
        intakeChannelProvider.overrideWithValue(channel),
      ],
    );
    unawaited(recordVoiceNote(ctx, captured));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('records, then Done makes a draft and opens review', (
    tester,
  ) async {
    await open(tester, FakeIntake(recorded: _recording));
    expect(find.text('Record the order'), findsOneWidget);
    expect(find.text('Listening…'), findsOneWidget);
    await tester.tap(find.text('Done, read order'));
    await tester.pumpAndSettle();
    expect(intake.calls, ['start', 'stop']);
    expect(drafts.audio, ['/cache/capture/r.ogg']);
    expect(find.text('stub:/capture/review/r1'), findsOneWidget);
  });

  testWidgets('microphone denied explains where to allow it', (tester) async {
    await open(tester, FakeIntake(start: RecordStart.denied));
    expect(find.textContaining('needs the microphone'), findsOneWidget);
    expect(find.text('Record again'), findsNothing);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(drafts.audio, isEmpty);
  });

  testWidgets('too short: record again', (tester) async {
    await open(tester, FakeIntake());
    await tester.tap(find.text('Done, read order'));
    await tester.pump();
    expect(find.text('That was too short. Speak for a few seconds.'), findsOne);
    intake.recorded = _recording;
    await tester.tap(find.text('Record again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Done, read order'));
    await tester.pumpAndSettle();
    expect(intake.calls, ['start', 'stop', 'start', 'stop']);
    expect(find.text('stub:/capture/review/r1'), findsOneWidget);
  });

  testWidgets('cancel deletes the recording; file picker is an option', (
    tester,
  ) async {
    await open(tester, FakeIntake());
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(intake.calls, ['start', 'cancel']);

    await open(tester, FakeIntake());
    await tester.tap(find.text('Choose a voice note file instead'));
    await tester.pumpAndSettle();
    expect(intake.calls, ['start', 'cancel', 'pick']);
    expect(drafts.audio, isEmpty);
  });
}
