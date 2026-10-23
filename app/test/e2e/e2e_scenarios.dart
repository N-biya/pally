import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/app.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/mappers/business_mappers.dart';
import 'package:parchi/core/db/mappers/catalog_mappers.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/notifications/notifications.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:parchi/core/sync/sync_controller.dart';
import 'package:parchi/core/sync/sync_scheduler.dart';
import 'package:parchi/features/capture/application/capture_worker.dart';
import 'package:parchi/features/capture/application/draft_queue.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/data/intake_channel.dart';
import 'package:parchi/features/capture/data/parse_client.dart';
import 'package:parchi/features/payments/presentation/widgets/payment_fields.dart';
import 'package:parchi/features/reminders/reminders_setup.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/capture/review_seed_test.dart' show cake, cake2lb, result;
import '../helpers/app_overrides.dart';
import '../helpers/fake_auth.dart';
import '../helpers/sample_models.dart';

/// QA-02 (ARCH §13): end-to-end flows through the real app — router,
/// screens, repositories and an in-memory Drift database — with only the
/// edges faked: the share intent, the AI call, the network and
/// notifications. Shared by `test/e2e/e2e_test.dart` (host, real clock)
/// and `integration_test/e2e_test.dart` (on a phone).
void defineE2eScenarios() {
  testWidgets('share text → review (mock AI) → save → visible in Today', (
    tester,
  ) async {
    final app = await _App.start(tester);
    app.intake.share('Ayesha: 2 pound cake kal 4 baje');
    // The review screen fills in from the AI result.
    await app.settle(until: _field('Ayesha'));
    expect(find.textContaining('Chocolate cake'), findsWidgets);
    expect(app.parseCalls, 1);

    await app.tap(find.text('Save order'));
    await app.settle(until: find.text('#1001')); // order detail
    await app.goToday();
    await app.settle(until: find.textContaining('1 order'));
    expect(find.text('Ayesha'), findsWidgets);
    expect(find.text('#1001'), findsWidgets);
    expect(await app.ordersInDb(), 1);
    await app.stop();
  });

  testWidgets('offline capture → reconnect → parsed → notification', (
    tester,
  ) async {
    final app = await _App.start(tester, online: false);
    app.intake.share('Ayesha: 2 pound cake kal 4 baje');
    await app.settle(
      until: find.text("We'll read it when you're back online."),
    );
    expect(app.parseCalls, 0);
    expect(app.backgroundScheduled, isTrue);

    // Back online: the background job reads the queue and notifies.
    // Runs in the app's zone while pumping: the open screens share the
    // database, so awaiting it on its own would deadlock the test clock.
    var done = false;
    unawaited(
      runCaptureQueue(
        app.db,
        app.prefs,
        client: app.parse,
        notifications: app.notifications,
      ).then((_) => done = true),
    );
    await app.settle(when: () => done);
    expect(app.parseCalls, 1);
    final shown = app.notifications.shown.single;
    expect(shown.title, isNotEmpty);
    final draftId = (await app.drafts()).single.id;
    expect(shown.route, '/capture/review/$draftId');

    // The open review screen picks the result up from the database.
    await app.settle(until: find.text('Save order'));
    expect(find.textContaining('Chocolate cake'), findsWidgets);
    await app.stop();
  });

  testWidgets('record payment → balance updates', (tester) async {
    final app = await _App.start(tester);
    app.intake.share('Ayesha: 2 pound cake kal 4 baje');
    await app.settle(until: find.text('Save order'));
    await app.tap(find.text('Save order'));
    // Order detail after saving: Rs 3,200 + Rs 250 delivery, all due.
    await app.settle(until: find.text('Record payment'));
    expect(find.text('Unpaid'), findsWidgets);
    expect(find.text('Rs 2,450'), findsNothing);

    await app.tap(find.text('Record payment'));
    await app.settle(until: find.text('Save payment'));
    await tester.enterText(
      find.descendant(
        of: find.byType(PaymentAmountField),
        matching: find.byType(EditableText),
      ),
      '1000',
    );
    await app.tap(find.text('Save payment'));
    await app.settle(until: find.text('Record payment'));
    await app.settle(until: find.text('Rs 2,450')); // balance left
    expect(await app.paymentsInDb(), 1);
    expect(find.text('Unpaid'), findsNothing);
    expect(find.text('Rs 1,000'), findsWidgets); // the payment row
    await app.stop();
  });
}

/// An input whose current text is [text].
Finder _field(String text) => find.byWidgetPredicate(
  (w) => w is EditableText && w.controller.text == text,
);

/// Share intent stand-in: shares arrive like warm-start intents.
class _FakeIntake implements IntakeChannel {
  final _shares = StreamController<SharedPayload>.broadcast();

  void share(String text) =>
      _shares.add((texts: [text], files: const [], rejected: 0));

  @override
  Stream<SharedPayload> get shares => _shares.stream;

  @override
  Future<SharedPayload?> initialShare() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

typedef _Shown = ({String title, String? route});

class _FakeNotifications extends AppNotifications {
  final shown = <_Shown>[];

  @override
  Future<void> init({ValueChanged<String>? onTap}) async {}

  @override
  Future<void> show({
    required int id,
    required NotifyChannel channel,
    required AppLocalizations l10n,
    required String title,
    required String body,
    String? route,
  }) async => shown.add((title: title, route: route));
}

class _FixedBusiness extends CurrentBusiness {
  @override
  String? build() => bizId;
}

class _App {
  _App._(this.tester, this.db, this.prefs);

  final WidgetTester tester;
  final AppDatabase db;
  final SharedPreferences prefs;
  final intake = _FakeIntake();
  final notifications = _FakeNotifications();
  final network = StreamController<bool>.broadcast();
  int parseCalls = 0;
  bool backgroundScheduled = false;

  /// The mock AI: the same structured result for any message, delivering
  /// today so the order shows on Today.
  Future<ParseOutcome> parse(Map<String, Object?> body) async {
    parseCalls++;
    final today = DateTime.now().toUtc().add(const Duration(hours: 5));
    final r = result();
    return ParseOk({
      ...r,
      'delivery': {
        ...(r['delivery']! as Map<String, Object?>),
        'date': today.toIso8601String().substring(0, 10),
      },
    });
  }

  static Future<_App> start(WidgetTester tester, {bool online = true}) async {
    // Tall enough that each screen builds whole (lists are lazy); on a
    // phone the real size is kept.
    if (tester.binding is! LiveTestWidgetsFlutterBinding) {
      tester.view.physicalSize = const Size(1080, 6000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
    }
    final db = inMemoryDatabase();
    // Unmount first (cancels Drift streams), then close on the real clock;
    // closing under the fake clock never completes.
    addTearDown(() => tester.runAsync(db.close));
    await tester.runAsync(() async {
      await db
          .into(db.businesses)
          .insert(
            fullBusiness()
                .copyWith(deletedAt: null, settings: const {})
                .toRow(),
          );
      await db.into(db.products).insert(cake.toRow());
      await db.into(db.productVariants).insert(cake2lb.toRow());
    });
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final app = _App._(tester, db, prefs);
    var up = online;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appStartProvider.overrideWith(() => FixedAppStart(AppStart.ready)),
          appDatabaseProvider.overrideWith(() => DatabaseController(db)),
          currentBusinessIdProvider.overrideWith(_FixedBusiness.new),
          ...authOverrides(fakeAuthRepository().repo),
          intakeChannelProvider.overrideWithValue(app.intake),
          parseClientProvider.overrideWithValue(app.parse),
          networkStatusProvider.overrideWithValue(() async* {
            yield up;
            yield* app.network.stream.map((v) => up = v);
          }),
          captureSchedulerProvider.overrideWithValue(() async {
            app.backgroundScheduled = true;
          }),
          // No real sync or notification plugins on the host.
          syncSchedulerProvider.overrideWithValue(null),
          remindersSetupProvider.overrideWithValue(null),
        ],
        child: const ParchiApp(),
      ),
    );
    await app.settle(until: find.text('Pally'));
    return app;
  }

  /// Pumps with the real clock until [until] shows (Drift streams need
  /// real time), failing after [timeout].
  /// Or until [when] returns true.
  Future<void> settle({
    Finder? until,
    bool Function()? when,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    bool ready() => until != null ? until.evaluate().isNotEmpty : when!();
    final target = until ?? 'condition';
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      if (ready()) return;
    }
    final shown = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? t.textSpan?.toPlainText())
        .whereType<String>()
        .take(40)
        .join(' | ');
    fail('Timed out waiting for $target. On screen: $shown');
  }

  /// Ends a scenario: unmounts the app (cancelling Drift streams) and
  /// lets debounce/snackbar timers run out before the binding checks.
  Future<void> stop() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  Future<void> tap(Finder f) async {
    // Let page transitions finish, or the tap hits the outgoing route.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.ensureVisible(f.first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(f.first);
    await tester.pump();
  }

  Future<void> goToday() async {
    tester.element(find.byType(Navigator).first).go('/today');
    await tester.pump();
  }

  Future<List<CaptureDraftRow>> drafts() async =>
      (await tester.runAsync(() => CaptureDraftRepository(db).queued()))! +
      (await tester.runAsync(
        () => db.select(db.captureDrafts).get(),
      ))!.where((d) => d.status != CaptureDraftStatus.queued).toList();

  Future<int> ordersInDb() async =>
      (await tester.runAsync(() => db.select(db.orders).get()))!.length;

  Future<int> paymentsInDb() async =>
      (await tester.runAsync(() => db.select(db.payments).get()))!.length;
}
