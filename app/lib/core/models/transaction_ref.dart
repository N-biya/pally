/// One rule for comparing payment transaction IDs (PSEC-01, PRD PAY-7):
/// upper-case, with spaces, tabs, line breaks and dashes removed, so
/// `TX-123`, `tx 123` and `TX123` are the same ID. Null when nothing is
/// left. The same rule runs in SQLite ([transactionRefNormSqlite], local
/// unique index) and in Postgres (generated column, server unique index);
/// all three are tested against the same examples.
String? normalizeTransactionRef(String? ref) {
  if (ref == null) return null;
  final norm = ref.replaceAll(RegExp(r'[ \t\r\n-]'), '').toUpperCase();
  return norm.isEmpty ? null : norm;
}

/// [normalizeTransactionRef] as a SQLite expression on `transaction_ref`.
const transactionRefNormSqlite =
    'NULLIF(UPPER(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE('
    "COALESCE(transaction_ref, ''), ' ', ''), '-', ''), char(9), ''), "
    "char(10), ''), char(13), '')), '')";

/// Thrown by `PaymentRepository.upsert` when another live payment in the
/// business already has this transaction ID. The UI checks first and shows
/// the existing payment; this is the guard behind it.
class DuplicateTransactionRefException implements Exception {
  const DuplicateTransactionRefException(this.existingPaymentId);

  final String existingPaymentId;

  @override
  String toString() => 'DuplicateTransactionRefException';
}
