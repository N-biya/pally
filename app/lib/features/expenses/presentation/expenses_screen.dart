import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/expense.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/expenses/data/expense_repository.dart';
import 'package:parchi/features/expenses/domain/expense_totals.dart';
import 'package:parchi/features/expenses/presentation/widgets/expense_sheet.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/expenses` (V2-G-02): the expense log by month with monthly totals.
class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.expensesTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => unawaited(ExpenseSheet.show(context)),
        icon: const Icon(PhosphorIconsBold.plus),
        label: Text(l10n.expenseAdd),
      ),
      body: switch (ref.watch(expensesProvider)) {
        AsyncData(value: final all) when all.isEmpty => ListView(
          children: [
            EmptyState(
              icon: PhosphorIconsRegular.receipt,
              headline: l10n.expensesEmptyTitle,
              message: l10n.expensesEmptyBody,
              action: ParchiButton(
                label: l10n.expenseAdd,
                icon: const Icon(PhosphorIconsBold.plus),
                onPressed: () => unawaited(ExpenseSheet.show(context)),
              ),
            ),
          ],
        ),
        AsyncData(value: final all) => ListView(
          padding: const EdgeInsetsDirectional.only(
            start: AppSpace.screen,
            end: AppSpace.screen,
            bottom: AppSpace.s56 * 2,
          ),
          children: [
            for (final m in expensesByMonth(all)) ..._month(context, m),
          ],
        ),
        AsyncError() => Center(child: Text(l10n.authErrUnknown)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  List<Widget> _month(BuildContext context, ExpenseMonth m) {
    final l10n = context.l10n;
    return [
      SectionHeader(
        DateFormat.yMMMM(l10n.localeName).format(m.month),
        trailing: MoneyText(m.totalPaisa, style: context.type.numM),
      ),
      Text(
        [
          for (final e in m.byCategory.entries)
            '${e.key.label(l10n)} ${formatMoney(e.value)}',
        ].join(' · '),
        style: context.type.caption,
      ),
      for (final e in m.expenses) _ExpenseTile(expense: e),
    ];
  }
}

class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile({required this.expense});

  final Expense expense;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final e = expense;
    return ListTile(
      contentPadding: EdgeInsetsDirectional.zero,
      leading: Icon(e.category.icon),
      title: Text(e.note ?? e.category.label(l10n)),
      subtitle: Text(
        [
          if (e.note != null) e.category.label(l10n),
          formatDate(e.date, l10n.localeName),
        ].join(' · '),
      ),
      trailing: MoneyText(e.amountPaisa),
      onTap: () => unawaited(ExpenseSheet.show(context, existing: e)),
    );
  }
}
