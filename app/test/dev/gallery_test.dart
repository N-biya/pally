import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/app.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/router/app_router.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:parchi/dev/dev_routes.dart';
import 'package:parchi/dev/gallery_screen.dart';
import 'package:parchi/dev/gallery_sections.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // The list's own Scrollable; inner ones (day strip, etc.) come after.
  final galleryList = find
      .descendant(
        of: find.byKey(GallerySections.listKey),
        matching: find.byType(Scrollable),
      )
      .first;

  test('no dev routes when disabled (release builds)', () {
    expect(DevRoutes.routes(enabled: false), isEmpty);
    expect(DevRoutes.routes(), hasLength(1), reason: 'tests run in debug');
  });

  Future<GoRouter> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ParchiApp()),
    );
    await tester.pumpAndSettle();
    return container.read(routerProvider);
  }

  testWidgets('gallery opens in debug, even when signed out', (tester) async {
    final router = await pumpApp(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ParchiApp)),
    );
    container.read(appStartProvider.notifier).set(AppStart.signedOut);
    await tester.pumpAndSettle();
    router.go(DevRoutes.gallery);
    await tester.pumpAndSettle();
    expect(find.byType(GalleryScreen), findsOneWidget);
    expect(find.text('Colour tokens'), findsOneWidget);
  });

  testWidgets('More tab links to the gallery in debug', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Component gallery'));
    await tester.pumpAndSettle();
    expect(find.byType(GalleryScreen), findsOneWidget);
  });

  testWidgets('toggles switch locale/direction and theme', (tester) async {
    final router = await pumpApp(tester);
    router.go(DevRoutes.gallery);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Status stamps (tap to press)'),
      300,
      scrollable: galleryList,
    );
    expect(find.text('CONFIRMED'), findsWidgets);

    await tester.tap(find.text('UR'));
    await tester.pumpAndSettle();
    expect(find.text('کنفرم'), findsWidgets);
    expect(
      Directionality.of(tester.element(find.byType(StatusStamp).first)),
      TextDirection.rtl,
    );

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(StatusStamp).first)).brightness,
      Brightness.dark,
    );

    await tester.tap(find.text('2×'));
    await tester.pumpAndSettle();
    expect(
      MediaQuery.textScalerOf(
        tester.element(find.byKey(GallerySections.listKey)),
      ).scale(10),
      20,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('every section builds without overflow at 2× in Urdu', (
    tester,
  ) async {
    final router = await pumpApp(tester);
    router.go(DevRoutes.gallery);
    await tester.pumpAndSettle();
    await tester.tap(find.text('UR'));
    await tester.tap(find.text('2×'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Slips'),
      400,
      scrollable: galleryList,
    );
    await tester.drag(galleryList, const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
