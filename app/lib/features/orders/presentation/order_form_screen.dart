import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/features/orders/application/order_form.dart';
import 'package:parchi/features/orders/application/order_form_saver.dart';
import 'package:parchi/features/orders/application/order_form_seed.dart';
import 'package:parchi/features/orders/data/capacity_checker.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';
import 'package:parchi/features/orders/presentation/widgets/order_customer_section.dart';
import 'package:parchi/features/orders/presentation/widgets/order_delivery_section.dart';
import 'package:parchi/features/orders/presentation/widgets/order_lines_section.dart';
import 'package:parchi/features/orders/presentation/widgets/order_money_section.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/orders/new` and `/orders/:id/edit` (ORD-02, FE §5.10).
class OrderFormScreen extends ConsumerWidget {
  const OrderFormScreen({super.key, this.orderId, this.customerId});

  /// Set when editing.
  final String? orderId;

  /// Preselected customer for a new order.
  final String? customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (orderId: orderId, customerId: customerId);
    return switch (ref.watch(orderFormSeedProvider(key))) {
      AsyncData(:final value) when value.missing => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.l10n.orderNotFound)),
      ),
      AsyncData(:final value) => _Body(seed: value),
      AsyncError() => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.l10n.authErrUnknown)),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.seed});
  final OrderFormSeed seed;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  // Created once: rebuilds must not reset what the seller typed.
  late final OrderForm form = OrderForm(
    existing: widget.seed.order,
    items: widget.seed.items,
    customer: widget.seed.customer,
    defaultDeliveryChargePaisa:
        widget.seed.business?.defaultDeliveryChargePaisa ?? 0,
  )..addListener(_changed);
  late final List<TimeWindow> presets = timeWindowPresets(widget.seed.business);
  bool _dirty = false;
  bool _tried = false;
  bool _saving = false;

  /// Capacity warnings from the last save attempt; shown once, then the
  /// seller may save anyway (ORD-08). Any edit clears them.
  List<CapacityWarning>? _warnings;

  void _changed() {
    _dirty = true;
    _warnings = null;
  }

  @override
  void dispose() {
    form.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (form.problems.isNotEmpty) {
      setState(() => _tried = true);
      return;
    }
    setState(() => _saving = true);
    try {
      if (_warnings == null) {
        final w = await ref.read(capacityCheckerProvider).check(form.date, [
          for (final l in form.lines)
            (productId: l.productId, quantity: l.quantity),
        ], excludeOrderId: form.existing?.id);
        if (!mounted) return;
        if (w.isNotEmpty) {
          setState(() => _warnings = w);
          return;
        }
      }
      final saved = await ref.read(orderFormSaverProvider).save(form);
      if (!mounted) return;
      _dirty = false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.orderSaved(saved.orderNumber))),
      );
      if (form.isEdit) {
        context.pop();
      } else {
        context.pushReplacement(Routes.order(saved.id));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _maybeLeave() async {
    final l10n = context.l10n;
    final ok = await ConfirmDestructiveSheet.show(
      context,
      title: l10n.orderDiscardTitle,
      message: l10n.orderDiscardBody,
      confirmLabel: l10n.orderDiscard,
    );
    if (ok && mounted) {
      _dirty = false;
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: form,
      builder: (context, _) {
        final problems = _tried ? form.problems : const <OrderFormProblem>{};
        return PopScope(
          canPop: !_dirty,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) unawaited(_maybeLeave());
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(form.isEdit ? l10n.orderFormEdit : l10n.orderFormNew),
            ),
            bottomNavigationBar: _Footer(
              form: form,
              saving: _saving,
              anyway: _warnings?.isNotEmpty ?? false,
              onSave: () => unawaited(_save()),
            ),
            body: ListView(
              padding: const EdgeInsetsDirectional.all(AppSpace.screen),
              children: [
                OrderCustomerSection(
                  form: form,
                  error: problems.contains(OrderFormProblem.customer)
                      ? l10n.orderNeedCustomer
                      : null,
                ),
                const SizedBox(height: AppSpace.s24),
                OrderLinesSection(
                  form: form,
                  error: problems.contains(OrderFormProblem.items)
                      ? l10n.orderNeedItems
                      : null,
                  warnings: [
                    for (final w in _warnings ?? const <CapacityWarning>[])
                      l10n.capacityOver(
                        w.name,
                        ltrIsolate(formatQuantity(w.total)),
                        formatDate(form.date!, l10n.localeName),
                        ltrIsolate(formatQuantity(w.capacity)),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpace.s24),
                OrderDeliverySection(
                  form: form,
                  presets: presets,
                  dateError: problems.contains(OrderFormProblem.date)
                      ? l10n.orderNeedDate
                      : null,
                ),
                const SizedBox(height: AppSpace.s24),
                OrderMoneySection(form: form),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Sticky footer: running total and the one stamp action.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.form,
    required this.saving,
    required this.anyway,
    required this.onSave,
  });

  final OrderForm form;
  final bool saving;

  /// Over capacity: the button confirms the override.
  final bool anyway;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.tokens.paperRaised,
          border: BorderDirectional(
            top: BorderSide(color: context.tokens.rule),
          ),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.orderTotal, style: context.type.caption),
                    MoneyText(form.totalPaisa, style: context.type.numL),
                  ],
                ),
              ),
              ParchiButton(
                label: anyway ? l10n.orderSaveAnyway : l10n.orderSave,
                variant: ParchiButtonVariant.stamp,
                icon: const Icon(PhosphorIconsRegular.check),
                loading: saving,
                onPressed: onSave,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
