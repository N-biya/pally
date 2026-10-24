import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/mappers/wire_base.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/expense.dart';
import 'package:parchi/core/sync/wire.dart';

extension ExpenseRowMapper on ExpenseRow {
  Expense toDomain() => Expense(
    id: id,
    businessId: businessId,
    date: date,
    category: category,
    amountPaisa: amount,
    note: note,
    receiptPath: receiptPath,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );
}

extension ExpenseMapper on Expense {
  ExpenseRow toRow() => ExpenseRow(
    id: id,
    businessId: businessId,
    date: date,
    category: category,
    amount: amountPaisa,
    note: note,
    receiptPath: receiptPath,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );

  WireRow toWire() => {
    ...baseToWire(this),
    'date': dateToWire(date),
    'category': category.dbValue,
    'amount': paisaToWire(amountPaisa),
    'note': note,
    'receipt_path': receiptPath,
  };
}

Expense expenseFromWire(WireRow j) => Expense(
  id: j.str('id'),
  businessId: j.str('business_id'),
  date: dateFromWire(j['date']),
  category: dbEnumFrom(ExpenseCategory.values, j.str('category')),
  amountPaisa: j.paisa('amount'),
  note: j.strOrNull('note'),
  receiptPath: j.strOrNull('receipt_path'),
  createdAt: j.ts('created_at'),
  updatedAt: j.ts('updated_at'),
  serverUpdatedAt: j.tsOrNull('server_updated_at'),
  deletedAt: j.tsOrNull('deleted_at'),
);
