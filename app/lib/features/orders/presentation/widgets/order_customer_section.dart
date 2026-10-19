import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/customer_repository.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/phone.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/orders/application/order_form.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Customer search-or-create (ORD-02). Typing searches saved customers;
/// whatever is typed becomes a new customer unless one is picked.
class OrderCustomerSection extends ConsumerStatefulWidget {
  const OrderCustomerSection({
    required this.form,
    super.key,
    this.error,
    this.suggestions = const [],
    this.wrap,
  });

  final OrderForm form;
  final String? error;

  /// "Did you mean" customers (AI review): one tap picks them.
  final List<Customer> suggestions;

  /// Decorates the name field (e.g. AI confidence).
  final Widget Function(Widget child)? wrap;

  @override
  ConsumerState<OrderCustomerSection> createState() => _State();
}

class _State extends ConsumerState<OrderCustomerSection> {
  late final _name = TextEditingController(text: widget.form.newCustomerName);
  late final _phone = TextEditingController(
    text: widget.form.newCustomerPhone,
  );
  List<Customer> _matches = const [];
  int _searchId = 0;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _search(String q) async {
    widget.form
      ..newCustomerName = q
      ..touch();
    final id = ++_searchId;
    final found = q.trim().isEmpty
        ? const <Customer>[]
        : await ref.read(customerRepositoryProvider).search(q);
    if (mounted && id == _searchId) {
      setState(() => _matches = found.take(5).toList());
    }
  }

  void _pick(Customer c) {
    widget.form.pickCustomer(c);
    _name.clear();
    _phone.clear();
    setState(() => _matches = const []);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final picked = widget.form.customer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.orderCustomer),
        if (picked != null)
          ListTile(
            contentPadding: EdgeInsetsDirectional.zero,
            leading: const Icon(PhosphorIconsRegular.user),
            title: Text(picked.name, style: context.type.bodyL),
            subtitle: picked.phone == null
                ? null
                : Ltr(child: Text(Phone.display(picked.phone!))),
            trailing: TextButton(
              onPressed: () => widget.form.pickCustomer(null),
              child: Text(l10n.orderCustomerChange),
            ),
          )
        else ...[
          (widget.wrap ?? (w) => w)(
            ParchiInput(
              label: l10n.customerName,
              hint: l10n.orderCustomerSearch,
              controller: _name,
              error: widget.error,
              onChanged: (v) => unawaited(_search(v)),
            ),
          ),
          if (_matches.isEmpty && widget.suggestions.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSpace.s8),
              child: Wrap(
                spacing: AppSpace.s8,
                runSpacing: AppSpace.s8,
                children: [
                  for (final c in widget.suggestions)
                    ActionChip(
                      avatar: const Icon(PhosphorIconsRegular.user, size: 18),
                      label: Text(
                        c.phone == null
                            ? c.name
                            : '${c.name} (${ltrIsolate(Phone.display(c.phone!))})',
                      ),
                      onPressed: () => _pick(c),
                    ),
                ],
              ),
            ),
          for (final c in _matches)
            ListTile(
              contentPadding: EdgeInsetsDirectional.zero,
              leading: const Icon(PhosphorIconsRegular.userCircle),
              title: Text(c.name),
              subtitle: c.phone == null
                  ? null
                  : Ltr(child: Text(Phone.display(c.phone!))),
              onTap: () => _pick(c),
            ),
          if (_name.text.trim().isNotEmpty) ...[
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                vertical: AppSpace.s8,
              ),
              child: Text(
                l10n.orderCustomerCreate(_name.text.trim()),
                style: context.type.caption.copyWith(
                  color: context.tokens.inkMuted,
                ),
              ),
            ),
            ParchiInput(
              label: l10n.orderNewCustomerPhone,
              controller: _phone,
              prefixText: '+92',
              forceLtr: true,
              keyboardType: TextInputType.phone,
              onChanged: (v) => widget.form
                ..newCustomerPhone = v
                ..touch(),
            ),
          ],
        ],
      ],
    );
  }
}
