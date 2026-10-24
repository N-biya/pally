import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/current_business.dart';
import 'package:parchi/core/data/synced_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/mappers/expense_mappers.dart';
import 'package:parchi/core/db/tables/synced_tables.dart';
import 'package:parchi/core/models/expense.dart';

/// Expense log (V2-G-02).
class ExpenseRepository
    extends SyncedRepository<Expenses, ExpenseRow, Expense> {
  ExpenseRepository(super.db, {required super.businessId, super.clock});

  @override
  $ExpensesTable get table => db.expenses;
  @override
  ExpenseRow toRow(Expense model) => model.toRow();
  @override
  Expense toDomain(ExpenseRow row) => row.toDomain();
  @override
  Map<String, Object?> toWire(Expense model) => model.toWire();
  @override
  Expense stamp(
    Expense model, {
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) => model.copyWith(updatedAt: updatedAt, deletedAt: deletedAt);

  /// Live expenses, newest day first.
  Stream<List<Expense>> watchNewestFirst() =>
      (live()..orderBy([
            (e) => OrderingTerm.desc(e.date),
            (e) => OrderingTerm.desc(e.createdAt),
          ]))
          .watch()
          .map((rows) => [for (final r in rows) r.toDomain()]);
}

final expenseRepositoryProvider = Provider<ExpenseRepository>(
  (ref) => ExpenseRepository(
    ref.watch(appDatabaseProvider),
    businessId: requireBusinessId(ref),
  ),
);

final expensesProvider = StreamProvider<List<Expense>>(
  (ref) => ref.watch(expenseRepositoryProvider).watchNewestFirst(),
);
