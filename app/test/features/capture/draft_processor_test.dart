import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/capture/application/draft_processor.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/data/parse_client.dart';

void main() {
  late AppDatabase db;
  late CaptureDraftRepository repo;
  late List<Map<String, Object?>> sent;
  late List<Duration> slept;
  var ai = true;

  setUp(() {
    db = inMemoryDatabase();
    repo = CaptureDraftRepository(db);
    sent = [];
    slept = [];
    ai = true;
  });
  tearDown(() => db.close());

  DraftProcessor processor(List<ParseOutcome> replies) => DraftProcessor(
    drafts: repo,
    client: (body) async {
      sent.add(body);
      return replies.removeAt(0);
    },
    aiEnabled: () => ai,
    sleep: (d) async => slept.add(d),
    clock: () => DateTime.utc(2026, 10, 19, 5),
  );

  Future<CaptureDraftRow> draft() async => (await repo.get(
    (await repo.addText(
      '[18/10, 10:00 am] Ayesha Khan: 1 cake, call 0300 1234567',
    )).id,
  ))!;

  test('success: redacted text sent, result stored, ready', () async {
    final d = await draft();
    final p = processor([
      const ParseOk({'isOrder': true}),
    ]);
    expect(await p.process(d.id), CaptureDraftStatus.readyForReview);
    expect(sent.single['text'], '1 cake, call [[PHONE_1]]');
    expect(sent.single['customerNameHint'], 'Ayesha Khan');
    expect(sent.single['clientToday'], '2026-10-19');
    expect(jsonEncode(sent).contains('0300'), isFalse);
    final after = (await repo.get(d.id))!;
    expect(jsonDecode(after.parseResultJson!), {'isOrder': true});
  });

  test('offline goes back to queued and stops the queue', () async {
    final a = await draft();
    final b = await draft();
    await processor([const ParseOffline()]).runQueue();
    expect((await repo.get(a.id))!.status, CaptureDraftStatus.queued);
    expect((await repo.get(b.id))!.status, CaptureDraftStatus.queued);
    expect(sent, hasLength(1));
  });

  test('ai_busy backs off and retries up to 3 times', () async {
    final d = await draft();
    final p = processor([
      const ParseFailed('ai_busy', retryAfter: Duration(seconds: 7)),
      const ParseFailed('ai_busy'),
      const ParseOk({'isOrder': true}),
    ]);
    expect(await p.process(d.id), CaptureDraftStatus.readyForReview);
    expect(slept, [const Duration(seconds: 7), const Duration(seconds: 8)]);

    final e = await draft();
    final busy = processor(
      List.filled(4, const ParseFailed('ai_busy'), growable: true),
    );
    expect(await busy.process(e.id), CaptureDraftStatus.failed);
    expect((await repo.get(e.id))!.error, 'ai_busy');
  });

  test('timeout: one wait for the server to wake, then failed', () async {
    final d = await draft();
    final p = processor([const ParseTimedOut(), const ParseTimedOut()]);
    expect(await p.process(d.id), CaptureDraftStatus.failed);
    expect(slept, [DraftProcessor.wakeWait]);
    expect((await repo.get(d.id))!.error, DraftError.waking);
  });

  test('quota and other codes fail straight away', () async {
    final d = await draft();
    await processor([const ParseFailed('quota_exceeded')]).process(d.id);
    final after = (await repo.get(d.id))!;
    expect(after.status, CaptureDraftStatus.failed);
    expect(after.error, 'quota_exceeded');
    expect(slept, isEmpty);
  });

  test('a failed draft can be read again', () async {
    final d = await draft();
    await processor([const ParseFailed('ai_failed')]).process(d.id);
    expect(
      await processor([
        const ParseOk({'isOrder': false}),
      ]).process(d.id),
      CaptureDraftStatus.readyForReview,
    );
  });

  test('AI reading off: nothing is sent', () async {
    ai = false;
    final d = await draft();
    expect(await processor([]).process(d.id), CaptureDraftStatus.queued);
    expect(sent, isEmpty);
  });

  test('audio is sent as base64 with its MIME type', () async {
    final dir = Directory.systemTemp.createTempSync('draft');
    addTearDown(() => dir.deleteSync(recursive: true));
    final f = File('${dir.path}/x.ogg')..writeAsBytesSync([1, 2, 3]);
    final d = await repo.addAudio(f.path);
    await processor([
      const ParseOk({'isOrder': true}),
    ]).process(d.id);
    expect(sent.single['audioBase64'], base64Encode([1, 2, 3]));
    expect(sent.single['audioMimeType'], 'audio/ogg');

    final gone = await repo.addAudio('${dir.path}/missing.ogg');
    await processor([]).process(gone.id);
    expect((await repo.get(gone.id))!.error, DraftError.audioMissing);
  });

  test('failure mapping from HTTP', () {
    expect(
      failureFrom(429, {'code': 'quota_exceeded'}),
      isA<ParseFailed>().having((f) => f.code, 'code', 'quota_exceeded'),
    );
    expect(
      failureFrom(503, {'code': 'ai_busy', 'retryAfter': 12}),
      isA<ParseFailed>().having(
        (f) => f.retryAfter,
        'retryAfter',
        const Duration(seconds: 12),
      ),
    );
    expect(failureFrom(504, 'gateway'), isA<ParseTimedOut>());
    expect(
      failureFrom(401, null),
      isA<ParseFailed>().having((f) => f.code, 'code', 'unauthorized'),
    );
  });
}
