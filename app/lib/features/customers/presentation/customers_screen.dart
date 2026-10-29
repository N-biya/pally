import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/phone.dart';
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/customers/data/customer_summaries.dart';
import 'package:parchi/features/customers/domain/fuzzy.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Customers tab (CUS-03, FE §5.14): name, phone, order count, outstanding
/// (stamp colour when > 0); sort recent / name / most due; search.
class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  CustomerSort _sort = CustomerSort.recent;
  String _query = '';

  void _open(String path) => unawaited(context.push(path));

  bool _matches(CustomerSummary s) {
    final q = _query.trim();
    if (q.isEmpty) return true;
    final digits = q.replaceAll(RegExp(r'\D'), '');
    final phone = s.customer.phone;
    return fuzzyNameMatch(s.customer.name, q) ||
        (digits.length >= 4 &&
            phone != null &&
            (phone.contains(digits) ||
                Phone.display(phone).replaceAll(' ', '').contains(digits)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rows = ref.watch(customerSummariesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.customersTitle),
        actions: [
          IconButton(
            tooltip: l10n.winBackTitle,
            icon: const Icon(PhosphorIconsRegular.megaphone),
            onPressed: () => _open(Routes.winBack),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.small(
        heroTag: 'add-customer',
        tooltip: l10n.addCustomer,
        onPressed: () => _open(Routes.editCustomer(Routes.newId)),
        child: const Icon(PhosphorIconsRegular.userPlus),
      ),
      body: switch (rows) {
        AsyncData(value: final all) when all.isEmpty => ListView(
          children: [
            EmptyState(
              illustration: const AppIllustration(Illustration.emptyCustomers),
              headline: l10n.customersEmptyTitle,
              message: l10n.customersEmptyBody,
              action: ParchiButton(
                label: l10n.addCustomer,
                onPressed: () => _open(Routes.editCustomer(Routes.newId)),
              ),
            ),
          ],
        ),
        AsyncData(value: final all) => _list(
          sortCustomers(all.where(_matches).toList(), _sort),
        ),
        AsyncError() => Center(child: Text(l10n.authErrUnknown)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Widget _list(List<CustomerSummary> rows) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.screen,
        AppSpace.s8,
        AppSpace.screen,
        AppSpace.s56 * 2,
      ),
      children: [
        ParchiInput(
          label: l10n.customersSearch,
          textInputAction: TextInputAction.search,
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: AppSpace.s12),
        Wrap(
          spacing: AppSpace.s8,
          children: [
            for (final (sort, label) in [
              (CustomerSort.recent, l10n.sortRecent),
              (CustomerSort.name, l10n.sortName),
              (CustomerSort.mostDue, l10n.sortDue),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _sort == sort,
                onSelected: (_) => setState(() => _sort = sort),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.s12),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.all(AppSpace.s24),
            child: Text(l10n.customersNoMatches),
          ),
        for (final s in rows)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s8),
            child: _CustomerRow(
              summary: s,
              onTap: () => _open(Routes.customer(s.customer.id)),
            ),
          ),
      ],
    );
  }
}

class _CustomerRow extends StatelessWidget {
  const _CustomerRow({required this.summary, required this.onTap});

  final CustomerSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final c = summary.customer;
    return Material(
      color: t.paperRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.slip),
        side: BorderSide(color: t.rule),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.slip),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.s12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.name,
                      style: type.bodyL.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (c.phone != null)
                      Ltr(
                        child: Text(
                          Phone.display(c.phone!),
                          style: type.numS.copyWith(color: t.inkMuted),
                        ),
                      ),
                    Text(
                      context.l10n.ordersCount(summary.orderCount),
                      style: type.caption,
                    ),
                  ],
                ),
              ),
              if (summary.outstandingPaisa > 0)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      context.l10n.outstanding,
                      style: type.caption.copyWith(color: t.stamp),
                    ),
                    MoneyText(summary.outstandingPaisa, tone: MoneyTone.due),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
