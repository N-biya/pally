import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/models/business.dart';
import 'package:parchi/features/catalog/application/catalog_list.dart';
import 'package:parchi/features/order_page/data/order_page_service.dart';
import 'package:parchi/features/order_page/presentation/order_page_screen.dart';

import '../../helpers/pump_widget.dart';
import '../../helpers/sample_models.dart';

class _FakeService implements OrderPageService {
  final checked = <String>[];

  @override
  Future<String?> check(String slug) async {
    checked.add(slug);
    return slug == 'taken-name' ? 'taken' : null;
  }

  @override
  Future<String?> save(String? slug) async => null;
}

void main() {
  test('slug format and suggestions', () {
    expect(slugFormatProblem('bia-bakes'), isNull);
    expect(slugFormatProblem('ab'), 'invalid', reason: 'too short');
    expect(slugFormatProblem('-bia'), 'invalid');
    expect(slugFormatProblem('bia--bakes'), 'invalid');
    expect(slugFormatProblem('Bia'), 'invalid', reason: 'lower case only');
    expect(suggestSlug("Bia's Bakes & Cakes!"), 'bia-s-bakes-cakes');
  });

  Future<_FakeService> pump(WidgetTester tester, Business b) async {
    final service = _FakeService();
    await pumpRouted(
      tester,
      OrderPageScreen(now: DateTime.utc(2026, 10, 25, 9)),
      overrides: [
        currentBusinessProvider.overrideWith((ref) => Stream.value(b)),
        catalogEntriesProvider.overrideWithValue(
          AsyncData([
            (
              product: fullProduct().copyWith(deletedAt: null, isActive: true),
              variants: const [],
              minPaisa: 0,
              maxPaisa: 0,
            ),
          ]),
        ),
        orderPageServiceProvider.overrideWithValue(service),
      ],
    );
    return service;
  }

  testWidgets('saved link shows share, QR and preview', (tester) async {
    await pump(
      tester,
      fullBusiness().copyWith(deletedAt: null, publicSlug: 'bia-bakes'),
    );
    expect(find.text('$orderPageBaseUrl/bia-bakes'), findsOneWidget);
    expect(find.text('Share link'), findsOneWidget);
    expect(find.text('Show QR'), findsOneWidget);
    expect(find.text('Take orders online'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(fullProduct().name),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(fullProduct().name), findsOneWidget);
  });

  testWidgets('a taken name is reported after the check', (tester) async {
    final service = await pump(
      tester,
      fullBusiness().copyWith(deletedAt: null, publicSlug: 'bia-bakes'),
    );
    await tester.enterText(find.byType(TextField).first, 'taken-name');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(service.checked, ['taken-name']);
    expect(find.text('Someone already uses that name'), findsOneWidget);
  });
}
