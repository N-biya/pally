import 'package:drift/drift.dart';

/// Makes an upsert write every column, nulls included.
///
/// Drift's `insertOnConflictUpdate(row)` reads a data class with
/// `nullToAbsent: true`, so on conflict a null field is left out of the
/// UPDATE and the old value stays: clearing a note, an address or a proof
/// would silently not stick. Whole-row writes go through this.
Insertable<D> fullRow<D>(Insertable<D> row) => _FullRow(row);

class _FullRow<D> implements Insertable<D> {
  const _FullRow(this._row);

  final Insertable<D> _row;

  @override
  Map<String, Expression<Object>> toColumns(bool nullToAbsent) =>
      _row.toColumns(false);
}
