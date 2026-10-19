import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/presentation/capture_queue_screen.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

class _FakeDrafts extends CaptureDraftRepository {
  _FakeDrafts() : super(inMemoryDatabase());
  final closed = <String>[];
  @override
  Future<void> close(String id, CaptureDraftStatus status) async =>
      closed.add('$id ${status.name}');
}

CaptureDraftRow d(
  String id,
  CaptureInputType type,
  CaptureDraftStatus status, {
  String? body,
}) => CaptureDraftRow(
  id: id,
  inputType: type,
  body: body,
  status: status,
  createdAt: t0,
);

void main() {
  late _FakeDrafts drafts;

  Future<void> pump(WidgetTester tester, List<CaptureDraftRow> rows) async {
    drafts = _FakeDrafts();
    await pumpRouted(
      tester,
      const CaptureQueueScreen(),
      stubs: ['/capture/review/:id'],
      overrides: [
        ...await appOverrides(),
        captureDraftRepositoryProvider.overrideWithValue(drafts),
        openDraftsProvider.overrideWith((ref) => Stream.value(rows)),
      ],
    );
  }

  testWidgets('drafts with status chips; tap opens review', (tester) async {
    await pump(tester, [
      d(
        't1',
        CaptureInputType.text,
        CaptureDraftStatus.readyForReview,
        body: '2 pound cake kal\nDHA',
      ),
      d('a1', CaptureInputType.audio, CaptureDraftStatus.queued),
      d('f1', CaptureInputType.text, CaptureDraftStatus.failed, body: 'x'),
    ]);
    expect(find.text('2 pound cake kal'), findsOneWidget);
    expect(find.text('Voice note'), findsOneWidget);
    expect(find.text('Ready to review'), findsOneWidget);
    expect(find.text('Waiting for internet'), findsOneWidget);
    expect(find.text("Couldn't read"), findsOneWidget);
    await tester.tap(find.text('2 pound cake kal'));
    await tester.pumpAndSettle();
    expect(find.text('stub:/capture/review/t1'), findsOneWidget);
  });

  testWidgets('swipe to discard asks first', (tester) async {
    await pump(tester, [
      d('a1', CaptureInputType.audio, CaptureDraftStatus.queued),
    ]);
    await tester.drag(find.text('Voice note'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Discard'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Tap again to confirm'));
    await tester.pumpAndSettle();
    expect(drafts.closed, ['a1 discarded']);
    expect(find.text('Removed from the queue'), findsOneWidget);
  });

  testWidgets('empty queue', (tester) async {
    await pump(tester, const []);
    expect(find.text('Nothing waiting'), findsOneWidget);
  });
}
