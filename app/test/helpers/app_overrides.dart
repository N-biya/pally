import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/router/start_redirect.dart';
import 'package:parchi/core/sync/sync_controller.dart';
import 'package:parchi/core/sync/sync_scheduler.dart';
import 'package:parchi/core/sync/sync_status.dart';
import 'package:parchi/core/widgets/sync_dot.dart';
import 'package:parchi/features/capture/application/draft_queue.dart';
import 'package:parchi/features/catalog/application/catalog_list.dart';
import 'package:parchi/features/customers/data/customer_summaries.dart';
import 'package:parchi/features/orders/application/order_form_seed.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/reminders/reminders_setup.dart';
import 'package:parchi/features/today/application/today.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_auth.dart';

/// Start state that never resolves itself (no Supabase in tests).
class FixedAppStart extends AppStartNotifier {
  FixedAppStart(this.initial);

  final AppStart initial;

  @override
  AppStart build() => initial;
}

/// Everything `ParchiApp` needs to build in a widget test.
Future<List<Override>> appOverrides({
  AppStart start = AppStart.ready,
  Map<String, Object> prefs = const {},
  MockAuthRepository? auth,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  return [
    sharedPreferencesProvider.overrideWithValue(
      await SharedPreferences.getInstance(),
    ),
    appStartProvider.overrideWith(() => FixedAppStart(start)),
    // No background parsing in widget tests (it needs the real DB).
    draftQueueProvider.overrideWithValue(null),
    // No syncing or connectivity plugin in widget tests.
    syncSchedulerProvider.overrideWithValue(null),
    remindersSetupProvider.overrideWithValue(null),
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    ...authOverrides(auth ?? fakeAuthRepository().repo),
  ];
}

/// Fixed, empty data for every screen's live queries, so full-app tests
/// never touch Drift on the fake clock.
List<Override> fixedDataOverrides() => [
  catalogEntriesProvider.overrideWithValue(const AsyncData([])),
  customerSummariesProvider.overrideWithValue(const AsyncData([])),
  orderEntriesProvider.overrideWithValue(const AsyncData([])),
  currentBusinessProvider.overrideWith((ref) => Stream.value(null)),
  waitingDraftsProvider.overrideWith((ref) => Stream.value(0)),
  syncStateProvider.overrideWithValue(const Synced()),
  orderFormSeedProvider.overrideWith(
    (ref, key) async => (
      order: null,
      items: const <OrderItem>[],
      customer: null,
      business: null,
      missing: key.orderId != null,
    ),
  ),
];
