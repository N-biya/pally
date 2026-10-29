import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/features/customers/domain/win_back.dart';

/// Every non-cancelled order's customer and day, for the "season" win-back
/// list. Karachi is UTC+5 all year, so SQLite can shift `created_at`.
final orderDaysProvider = StreamProvider<List<OrderDay>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db
      .customSelect(
        '''
SELECT o.customer_id,
  COALESCE(o.delivery_date, date(o.created_at, '+5 hours')) AS day
FROM orders o
WHERE o.business_id = ? AND o.deleted_at IS NULL
  AND o.status != 'cancelled' AND o.customer_id IS NOT NULL
''',
        variables: [Variable(requireBusinessId(ref))],
        readsFrom: {db.orders},
      )
      .map(
        (row) => (
          customerId: row.read<String>('customer_id'),
          day: row.read<String>('day'),
        ),
      )
      .watch();
});
