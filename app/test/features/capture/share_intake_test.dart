import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/capture/application/share_intake.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/data/intake_channel.dart';

import '../../helpers/fake_intake.dart';

class _FakeChannel extends FakeIntake {
  _FakeChannel(SharedPayload? initial) : super(initial: initial);
}

void main() {
  late AppDatabase db;
  late CaptureDraftRepository repo;
  late ShareIntakeService service;
  late Directory tmp;

  setUp(() {
    db = inMemoryDatabase();
    repo = CaptureDraftRepository(db);
    service = ShareIntakeService(repo);
    tmp = Directory.systemTemp.createTempSync('intake');
  });
  tearDown(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  SharedFile file(String kind, {int bytes = 1000, int? ms}) {
    final f = File('${tmp.path}/${kind}_$bytes.bin')..writeAsBytesSync([1]);
    return (
      path: f.path,
      mime: kind == 'audio' ? 'audio/ogg' : 'image/jpeg',
      kind: kind,
      bytes: bytes,
      durationMs: ms,
    );
  }

  SharedPayload payload({
    List<String> texts = const [],
    List<SharedFile> files = const [],
    int rejected = 0,
  }) => (texts: texts, files: files, rejected: rejected);

  test('texts are joined into one draft → review', () async {
    final o = await service.handle(payload(texts: ['2 cake', ' kal ', '']));
    final id = (o as OpenReview).draftId;
    final d = (await repo.get(id))!;
    expect(d.body, '2 cake\nkal');
    expect(d.inputType, CaptureInputType.text);
    expect(d.status, CaptureDraftStatus.queued);
    expect(routeFor(o), '/capture/review/$id');
  });

  test('an allowed voice note becomes an audio draft', () async {
    final o = await service.handle(payload(files: [file('audio', ms: 40000)]));
    final d = (await repo.get((o as OpenReview).draftId))!;
    expect(d.inputType, CaptureInputType.audio);
    expect(d.audioPath, isNotNull);
  });

  test('too long / too big audio is rejected and deleted', () async {
    final long = file('audio', ms: 200000);
    final big = file('audio', bytes: 6 * 1024 * 1024);
    final o = await service.handle(payload(files: [long, big], rejected: 1));
    expect(o, isA<NothingUsable>());
    expect(o.rejected, 3);
    expect(File(long.path).existsSync(), isFalse);
  });

  test('a picture alone goes to the payment flow', () async {
    final img = file('image');
    final o = await service.handle(payload(files: [img]));
    expect((o as OpenPayment).imagePath, img.path);
    expect(routeFor(o), startsWith('/payments/new?draftImage='));
  });

  test('several items open the queue; the picture is kept', () async {
    final o = await service.handle(
      payload(texts: ['1 cake'], files: [file('audio'), file('image')]),
    );
    expect(o, isA<OpenQueue>());
    final open = await repo.watchOpen().first;
    expect(open.map((d) => d.inputType).toSet(), {
      CaptureInputType.text,
      CaptureInputType.audio,
      CaptureInputType.image,
    });
  });

  test('closing a draft deletes its audio', () async {
    final a = file('audio');
    final o = await service.handle(payload(files: [a]));
    final id = (o as OpenReview).draftId;
    await repo.close(id, CaptureDraftStatus.discarded);
    expect(File(a.path).existsSync(), isFalse);
    expect(await repo.watchOpen().first, isEmpty);
  });

  test('cold and warm shares both navigate; rejections reported', () async {
    final channel = _FakeChannel(payload(texts: ['first']));
    final routes = <String>[];
    final rejected = <int>[];
    final intake = ShareIntake(
      channel: channel,
      handle: service.handle,
      navigate: routes.add,
      onRejected: rejected.add,
    );
    await intake.start();
    channel.controller.add(payload(rejected: 2));
    channel.controller.add(payload(texts: ['second']));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(routes, hasLength(2));
    expect(rejected, [2]);
    await intake.dispose();
  });

  test('platform maps are decoded defensively', () {
    expect(parsePayload(null), isNull);
    final p = parsePayload({
      'texts': ['hi', 3, '  '],
      'files': [
        {'path': '/a', 'mime': 'audio/ogg', 'kind': 'audio', 'bytes': 9},
        {'path': 1},
      ],
      'rejected': 1,
    })!;
    expect(p.texts, ['hi']);
    expect(p.files.single.path, '/a');
    expect(p.rejected, 1);
  });

  test('fuzz: huge, binary-looking and malformed shares stay bounded', () {
    final huge = parsePayload({
      'texts': ['x' * 5000000, for (var i = 0; i < 50; i++) 'order $i'],
    })!;
    expect(huge.texts.first.length, maxSharedTextChars);
    expect(huge.texts, hasLength(maxSharedTexts));

    // Binary disguised as text is just text: kept, bounded, never executed.
    final binary = String.fromCharCodes([0, 1, 2, 0xFFFD, 0x7F, 10]);
    expect(
      parsePayload({
        'texts': [binary],
      })!.texts.single,
      binary,
    );

    // Missing URI / unsupported MIME arrive as malformed or rejected files.
    final files = parsePayload({
      'files': [
        {'mime': 'audio/ogg', 'kind': 'audio', 'bytes': 9},
        {'path': '/a', 'mime': 'application/x-msdownload'},
        'not a map',
      ],
      'rejected': 2,
    })!;
    expect(files.files, isEmpty);
    expect(files.rejected, 2);
    expect(parsePayload('garbage'), isNull);
    expect(parsePayload({'texts': 'not a list'})!.texts, isEmpty);
  });

  test('no platform plugin: initialShare is null', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(
      await MethodChannelIntake(
        const MethodChannel('test/none'),
      ).initialShare(),
      isNull,
    );
  });
}
