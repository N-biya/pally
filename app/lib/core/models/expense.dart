import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/synced_model.dart';

part 'expense.freezed.dart';

/// A business expense (V2-G-02). [date] is a Karachi calendar day as a
/// UTC midnight.
@freezed
abstract class Expense with _$Expense implements SyncedModel {
  const factory Expense({
    required String id,
    required String businessId,
    required DateTime date,
    required ExpenseCategory category,

    /// Always positive.
    required int amountPaisa,
    required DateTime createdAt,
    required DateTime updatedAt,
    String? note,

    /// Reserved for a receipt photo's storage key; not uploaded yet.
    String? receiptPath,
    DateTime? serverUpdatedAt,
    DateTime? deletedAt,
  }) = _Expense;
}
