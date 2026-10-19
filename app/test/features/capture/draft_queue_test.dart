import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/capture/application/draft_processor.dart';
import 'package:parchi/features/capture/application/draft_queue.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/data/parse_client.dart';

void main() {
  late AppDatabase db;
  late CaptureDraftRepository repo;
  setUp(() {
    db = inMemoryDatabase();
    repo = CaptureDraftRepository(db);
  });
  tearDown(() => db.close());

  test(
    'reads new drafts; offline schedules background, online resumes',
    () async {
      var online = false;
      var scheduled = 0;
      final open = StreamController<List<CaptureDraftStatus>>();
      final net = StreamController<bool>();
      final runner = DraftQueueRunner(
        processor: DraftProcessor(
          drafts: repo,
          client: (_) async =>
              online ? const ParseOk({'isOrder': true}) : const ParseOffline(),
          aiEnabled: () => true,
        ),
        openDrafts: open.stream,
        online: net.stream,
        scheduleBackground: () async => scheduled++,
      );
      final d = await repo.addText('1 cake');

      open.add([CaptureDraftStatus.queued]);
      await pumpEventQueue();
      await runner.kick();
      expect((await repo.get(d.id))!.status, CaptureDraftStatus.queued);
      expect(scheduled, greaterThan(0));

      // While offline, draft changes don't spin the queue.
      final before = scheduled;
      open.add([CaptureDraftStatus.queued]);
      await pumpEventQueue();
      expect(scheduled, before);

      online = true;
      net.add(true);
      await pumpEventQueue();
      await runner.kick();
      expect((await repo.get(d.id))!.status, CaptureDraftStatus.readyForReview);

      await runner.dispose();
      await open.close();
      await net.close();
    },
  );
}
