import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/settings/ai_settings.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/data/intake_channel.dart';
import 'package:parchi/features/capture/presentation/paste_screen.dart';
import 'package:parchi/features/capture/presentation/voice_pick.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

/// Records drafts without touching Drift on the fake clock.
class _FakeDrafts extends CaptureDraftRepository {
  _FakeDrafts() : super(inMemoryDatabase());
  final added = <(String, OrderSource)>[];

  @override
  Future<CaptureDraftRow> addText(
    String text, {
    OrderSource source = OrderSource.whatsappText,
  }) async {
    added.add((text, source));
    return CaptureDraftRow(
      id: 'd1',
      inputType: CaptureInputType.text,
      body: text,
      status: CaptureDraftStatus.queued,
      createdAt: t0,
    );
  }

  @override
  Future<CaptureDraftRow> addAudio(String path) async => CaptureDraftRow(
    id: 'a1',
    inputType: CaptureInputType.audio,
    audioPath: path,
    status: CaptureDraftStatus.queued,
    createdAt: t0,
  );
}

class _Channel implements IntakeChannel {
  _Channel(this.file);
  final SharedFile? file;
  @override
  Future<SharedPayload?> initialShare() async => null;
  @override
  Stream<SharedPayload> get shares => const Stream.empty();
  @override
  Future<SharedFile?> pickAudio() async => file;
}

void main() {
  late _FakeDrafts drafts;

  Future<void> pump(WidgetTester tester, {bool ai = true}) async {
    drafts = _FakeDrafts();
    await pumpRouted(
      tester,
      const PasteScreen(),
      stubs: ['/capture/review/:id'],
      overrides: [
        ...await appOverrides(prefs: {AiReadingEnabled.key: ai}),
        captureDraftRepositoryProvider.overrideWithValue(drafts),
      ],
    );
  }

  testWidgets('paste from clipboard, then read → paste draft → review', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.getData'
          ? {'text': '  2 pound cake kal  '}
          : null,
    );
    await pump(tester);
    await tester.tap(find.text('Paste from clipboard'));
    await tester.pumpAndSettle();
    expect(find.text('2 pound cake kal'), findsOneWidget);
    expect(find.text('16 / 4,000'), findsOneWidget);
    await tester.tap(find.text('Read order'));
    await tester.pumpAndSettle();
    expect(drafts.added, [('2 pound cake kal', OrderSource.paste)]);
    expect(find.text('stub:/capture/review/d1'), findsOneWidget);
  });

  testWidgets('empty message says so', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Read order'));
    await tester.pumpAndSettle();
    expect(find.text("Paste or type the customer's message first."), findsOne);
    expect(drafts.added, isEmpty);
  });

  testWidgets('AI reading off: the button continues to the form', (
    tester,
  ) async {
    await pump(tester, ai: false);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('a picked voice note becomes a draft and opens review', (
    tester,
  ) async {
    final drafts = _FakeDrafts();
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
        intakeChannelProvider.overrideWithValue(
          _Channel((
            path: '/cache/capture/x.ogg',
            mime: 'audio/ogg',
            kind: 'audio',
            bytes: 9000,
            durationMs: 20000,
          )),
        ),
      ],
    );
    unawaited(pickVoiceNote(ctx, captured));
    await tester.pumpAndSettle();
    expect(find.text('stub:/capture/review/a1'), findsOneWidget);
  });
}
