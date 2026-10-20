import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderFamily;
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/prep/domain/prep_aggregation.dart';
import 'package:parchi/features/today/application/today.dart';

/// Which prep list: a Karachi day (UTC midnight) and the two toggles.
typedef PrepQuery = ({DateTime day, bool includeNew, bool byWindow});

/// The day's prep list, live (PRP-01). Built from the shared orders feed,
/// which already joins items, so it updates as orders change.
final ProviderFamily<AsyncValue<List<PrepGroup>>, PrepQuery> prepListProvider =
    Provider.family(
      (ref, q) => ref
          .watch(orderEntriesProvider)
          .whenData(
            (all) => aggregatePrep(
              [for (final e in ordersForDay(all, q.day)) e.view],
              includeNew: q.includeNew,
              byWindow: q.byWindow,
            ),
          ),
    );
