import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:parchi/features/prep/application/prep_list.dart';
import 'package:parchi/features/prep/data/prep_checks_repository.dart';
import 'package:parchi/features/prep/domain/prep_aggregation.dart';
import 'package:parchi/features/prep/presentation/prep_list_screen.dart';

import '../../helpers/app_overrides.dart';
import '../../helpers/pump_widget.dart';

class _FakeChecks extends PrepChecksRepository {
  _FakeChecks() : super(inMemoryDatabase());
  final sets = <String>[];
  @override
  Future<void> set(DateTime day, String key, {required bool checked}) async =>
      sets.add('$key $checked');
}

PrepLine line(
  String key,
  String name,
  double qty, {
  String? variant,
  bool fromNew = false,
  List<PrepNote> notes = const [],
}) => PrepLine(key: key, name: name, variantName: variant)
  ..quantity = qty
  ..fromNew = fromNew
  ..notes.addAll(notes);

final day = DateTime.utc(2026, 10, 20);

void main() {
  test('checks repository: tick, untick, per day', () async {
    final db = inMemoryDatabase();
    addTearDown(db.close);
    final repo = PrepChecksRepository(db);
    await repo.set(day, 'cake:2lb', checked: true);
    await repo.set(day, 'cupcakes:', checked: true);
    await repo.set(day, 'cupcakes:', checked: false);
    await repo.set(day.add(const Duration(days: 1)), 'x', checked: true);
    expect(await repo.watch(day).first, {'cake:2lb'});
  });

  late _FakeChecks checks;

  Future<void> pump(
    WidgetTester tester,
    List<PrepGroup> Function(PrepQuery q) groups, {
    Set<String> ticked = const {},
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    checks = _FakeChecks();
    await pumpRouted(
      tester,
      PrepListScreen(day: day),
      pushed: true,
      locale: locale,
      overrides: [
        ...await appOverrides(),
        prepListProvider.overrideWith((ref, q) => AsyncData(groups(q))),
        prepChecksProvider.overrideWith((ref, d) => Stream.value(ticked)),
        prepChecksRepositoryProvider.overrideWithValue(checks),
      ],
    );
  }

  final cake = line(
    'cake:2lb',
    'Chocolate cake',
    7,
    variant: '2 lb',
    fromNew: true,
    notes: [(orderNumber: 1024, note: 'Happy Birthday Ali')],
  );
  final cupcakes = line('cupcakes:', 'Cupcakes', 60);

  testWidgets('rows: quantity, item — variant, NEW, notes; tick saves', (
    tester,
  ) async {
    await pump(
      tester,
      (q) => [
        (start: null, end: null, anyTime: false, lines: [cake, cupcakes]),
      ],
      ticked: {'cupcakes:'},
    );
    expect(find.text('7'), findsOneWidget);
    expect(find.text('Chocolate cake — 2 lb'), findsOneWidget);
    expect(find.byType(StatusStamp), findsOneWidget);
    expect(find.text('#1024  “Happy Birthday Ali”'), findsOneWidget);
    final struck = tester.widget<AnimatedDefaultTextStyle>(
      find
          .ancestor(
            of: find.text('Cupcakes'),
            matching: find.byType(AnimatedDefaultTextStyle),
          )
          .first,
    );
    expect(struck.style.decoration, TextDecoration.lineThrough);
    await tester.tap(find.text('Chocolate cake — 2 lb'));
    await tester.pump();
    expect(checks.sets, ['cake:2lb true']);
  });

  testWidgets('toggles change the query; grouped shows windows', (
    tester,
  ) async {
    final seen = <PrepQuery>[];
    await pump(tester, (q) {
      seen.add(q);
      return q.byWindow
          ? [
              (start: 600, end: 720, anyTime: false, lines: [cake]),
              (start: null, end: null, anyTime: true, lines: [cupcakes]),
            ]
          : [
              (start: null, end: null, anyTime: false, lines: [cake, cupcakes]),
            ];
    });
    await tester.tap(find.text('Group by time'));
    await tester.pumpAndSettle();
    expect(find.text('Any time'), findsOneWidget);
    expect(find.textContaining('10'), findsWidgets);
    await tester.tap(find.text('Include new orders'));
    await tester.pumpAndSettle();
    expect(seen.last, (day: day, includeNew: false, byWindow: true));
  });

  testWidgets('empty day', (tester) async {
    await pump(tester, (q) => const []);
    expect(find.text('Nothing to prepare for this day.'), findsOneWidget);
  });

  testWidgets('renders in Urdu', (tester) async {
    await pump(
      tester,
      (q) => [
        (start: null, end: null, anyTime: false, lines: [cake]),
      ],
      locale: const Locale('ur'),
    );
    expect(find.text('تیاری کی فہرست'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
