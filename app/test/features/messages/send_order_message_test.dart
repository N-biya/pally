import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/data/messaging_repositories.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/database_opener.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/core/utils/share.dart';
import 'package:parchi/features/messages/application/order_messages.dart';
import 'package:parchi/features/messages/application/template_admin.dart';
import 'package:parchi/features/orders/data/order_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/sample_models.dart';

class _Business extends CurrentBusiness {
  @override
  String? build() => bizId;
}

void main() {
  Future<({List<Uri> opened, List<String?> shared})> send(
    WidgetTester tester, {
    required String? phone,
  }) async {
    late AppDatabase db;
    final opened = <Uri>[];
    final shared = <String?>[];
    late WidgetRef ref;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.runAsync(() async {
      db = inMemoryDatabase();
      await BusinessRepository(db).saveFromServer(fullBusiness());
      await CustomerRepository(
        db,
        businessId: bizId,
      ).upsert(fullCustomer().copyWith(phone: phone, deletedAt: null));
      await TemplateAdmin(
        MessageTemplateRepository(db, businessId: bizId),
      ).restoreDefaults();
      await OrderService(db: db, businessId: bizId).save(
        minimalOrder().copyWith(id: 'o1', customerId: fullCustomer().id),
        [
          (
            id: null,
            productId: null,
            variantId: null,
            itemName: 'Cake',
            variantName: null,
            quantity: 1,
            unitPricePaisa: 150000,
            customNote: null,
          ),
        ],
      );
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => DatabaseController(db)),
          currentBusinessIdProvider.overrideWith(_Business.new),
          sharedPreferencesProvider.overrideWithValue(prefs),
          sharerProvider.overrideWithValue(({text, files = const []}) async {
            shared.add(text);
          }),
          contactLauncherProvider.overrideWithValue(
            ContactLauncher(
              open: (u) async {
                opened.add(u);
                return true;
              },
            ),
          ),
        ],
        child: Consumer(
          builder: (context, r, _) {
            ref = r;
            return const SizedBox();
          },
        ),
      ),
    );

    final ok = await tester.runAsync(
      () => sendOrderMessage(
        ref,
        orderId: 'o1',
        kind: TemplateKind.confirmation,
      ),
    );
    expect(ok, isTrue);
    await tester.runAsync(db.close);
    return (opened: opened, shared: shared);
  }

  testWidgets('with a phone: opens WhatsApp with the rendered text', (
    tester,
  ) async {
    final r = await send(tester, phone: '+923001234567');
    expect(r.opened.single.host, 'wa.me');
    expect(r.opened.single.queryParameters['text'], contains('Cake'));
    expect(r.shared, isEmpty);
  });

  testWidgets('without a phone: opens the share sheet with the text', (
    tester,
  ) async {
    final r = await send(tester, phone: null);
    expect(r.opened, isEmpty);
    expect(r.shared.single, contains('Cake'));
  });
}
