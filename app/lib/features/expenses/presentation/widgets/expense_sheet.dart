import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/expense.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/money_input.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/expenses/data/expense_repository.dart';
import 'package:parchi/features/payments/presentation/widgets/payment_fields.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:uuid/uuid.dart';

extension ExpenseCategoryLabel on ExpenseCategory {
  String label(AppLocalizations l10n) => switch (this) {
    ExpenseCategory.ingredients => l10n.expenseIngredients,
    ExpenseCategory.packaging => l10n.expensePackaging,
    ExpenseCategory.delivery => l10n.expenseDelivery,
    ExpenseCategory.other => l10n.expenseOther,
  };

  IconData get icon => switch (this) {
    ExpenseCategory.ingredients => PhosphorIconsRegular.basket,
    ExpenseCategory.packaging => PhosphorIconsRegular.package,
    ExpenseCategory.delivery => PhosphorIconsRegular.moped,
    ExpenseCategory.other => PhosphorIconsRegular.dotsThreeCircle,
  };
}

/// Quick add / edit an expense (V2-G-02): amount, category, day, note.
class ExpenseSheet extends ConsumerStatefulWidget {
  const ExpenseSheet({super.key, this.existing});

  final Expense? existing;

  static Future<void> show(BuildContext context, {Expense? existing}) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => ExpenseSheet(existing: existing),
      );

  @override
  ConsumerState<ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends ConsumerState<ExpenseSheet> {
  late final _amount = TextEditingController(
    text: widget.existing == null
        ? ''
        : moneyInputText(widget.existing!.amountPaisa),
  );
  late final _note = TextEditingController(text: widget.existing?.note);
  late ExpenseCategory _category =
      widget.existing?.category ?? ExpenseCategory.ingredients;
  late DateTime _date = widget.existing?.date ?? karachiDay(DateTime.now());
  String? _amountError;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = karachiDay(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_date.year, _date.month, _date.day),
      firstDate: DateTime(today.year - 2),
      lastDate: DateTime(today.year, today.month, today.day),
    );
    if (picked != null) {
      setState(
        () => _date = DateTime.utc(picked.year, picked.month, picked.day),
      );
    }
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final paisa = parseMoneyInput(_amount.text);
    if (paisa == null || paisa <= 0) {
      setState(
        () => _amountError = _amount.text.trim().isEmpty
            ? l10n.expenseAmountRequired
            : l10n.moneyInvalid,
      );
      return;
    }
    final repo = ref.read(expenseRepositoryProvider);
    final now = DateTime.now().toUtc();
    final note = _note.text.trim();
    final base =
        widget.existing ??
        Expense(
          id: const Uuid().v7(),
          businessId: repo.businessId,
          date: _date,
          category: _category,
          amountPaisa: paisa,
          createdAt: now,
          updatedAt: now,
        );
    await repo.upsert(
      base.copyWith(
        date: _date,
        category: _category,
        amountPaisa: paisa,
        note: note.isEmpty ? null : note,
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final ok = await ConfirmDestructiveSheet.show(
      context,
      title: l10n.expenseDeleteTitle,
      message: l10n.expenseDeleteBody,
    );
    if (!ok) return;
    await ref.read(expenseRepositoryProvider).softDelete(widget.existing!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: AppSpace.s12);
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppSpace.screen,
        end: AppSpace.screen,
        top: AppSpace.s24,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpace.s16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null ? l10n.expenseAdd : l10n.expenseEdit,
              style: context.type.titleM,
            ),
            gap,
            ParchiInput(
              label: l10n.expenseAmount,
              controller: _amount,
              prefixText: 'Rs',
              forceLtr: true,
              style: context.type.numL,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              error: _amountError,
              onChanged: (_) {
                if (_amountError != null) setState(() => _amountError = null);
              },
            ),
            gap,
            PaymentChoice<ExpenseCategory>(
              label: l10n.expenseCategory,
              values: ExpenseCategory.values,
              selected: _category,
              labelOf: (c) => c.label(l10n),
              iconOf: (c) => c.icon,
              onSelected: (c) => setState(() => _category = c),
            ),
            gap,
            ListTile(
              contentPadding: EdgeInsetsDirectional.zero,
              leading: const Icon(PhosphorIconsRegular.calendarBlank),
              title: Text(formatDate(_date, l10n.localeName)),
              onTap: _pickDate,
            ),
            ParchiInput(
              label: l10n.expenseNote,
              controller: _note,
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: AppSpace.s16),
            ParchiButton(label: l10n.save, expand: true, onPressed: _save),
            if (widget.existing != null)
              ParchiButton(
                label: l10n.expenseDelete,
                variant: ParchiButtonVariant.text,
                onPressed: _delete,
              ),
          ],
        ),
      ),
    );
  }
}
