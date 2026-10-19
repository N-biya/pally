import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/features/orders/application/order_form.dart';
import 'package:parchi/features/orders/application/order_form_saver.dart';
import 'package:parchi/features/orders/data/capacity_checker.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';
import 'package:parchi/features/orders/presentation/widgets/order_customer_section.dart';
import 'package:parchi/features/orders/presentation/widgets/order_delivery_section.dart';
import 'package:parchi/features/orders/presentation/widgets/order_lines_section.dart';
import 'package:parchi/features/orders/presentation/widgets/order_money_section.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Wraps a form part (e.g. with an `AiField`). Field names: `customer`,
/// `type`, `date`, `time`, `address`.
typedef FieldWrap = Widget Function(String field, Widget child);
typedef LineWrap = Widget Function(int index, Widget row);

/// Extras the review screen layers on the plain order form (CAP-04).
class EditorDecor {
  const EditorDecor({
    this.header = const [],
    this.afterItems = const [],
    this.beforeMoney = const [],
    this.suggestions = const [],
    this.wrapField,
    this.wrapLine,
  });

  /// Above the customer (e.g. the original message).
  final List<Widget> header;

  /// Under the lines (e.g. items the AI couldn't match).
  final List<Widget> afterItems;

  /// Above money/notes (e.g. payment mention, missing info).
  final List<Widget> beforeMoney;

  /// "Did you mean" customers.
  final List<Customer> suggestions;
  final FieldWrap? wrapField;
  final LineWrap? wrapLine;
}

/// The order form body shared by manual entry/edit (ORD-02) and AI review
/// (CAP-04): sections, validation, capacity check (ORD-08), discard
/// confirmation, sticky total + save. The caller owns [form].
class OrderEditor extends ConsumerStatefulWidget {
  const OrderEditor({
    required this.form,
    required this.presets,
    required this.title,
    required this.onSaved,
    super.key,
    this.save,
    this.decor = const EditorDecor(),
    this.actions = const [],
  });

  final OrderForm form;
  final List<TimeWindow> presets;
  final String title;

  /// Defaults to [OrderFormSaver.save].
  final Future<Order> Function(OrderForm form)? save;

  /// After a successful save (navigate, close the draft…).
  final void Function(BuildContext context, Order saved) onSaved;
  final EditorDecor decor;
  final List<Widget> actions;

  @override
  ConsumerState<OrderEditor> createState() => _OrderEditorState();
}

class _OrderEditorState extends ConsumerState<OrderEditor> {
  OrderForm get form => widget.form;
  bool _dirty = false;
  bool _tried = false;
  bool _saving = false;

  /// Capacity warnings from the last save attempt; shown once, then the
  /// seller may save anyway (ORD-08). Any edit clears them.
  List<CapacityWarning>? _warnings;

  @override
  void initState() {
    super.initState();
    form.addListener(_changed);
  }

  @override
  void dispose() {
    form.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    _dirty = true;
    _warnings = null;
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
      final saved =
          await (widget.save ?? ref.read(orderFormSaverProvider).save)(
            form,
          );
      if (!mounted) return;
      _dirty = false;
      widget.onSaved(context, saved);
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
    final decor = widget.decor;
    const gap = SizedBox(height: AppSpace.s24);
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
            appBar: AppBar(title: Text(widget.title), actions: widget.actions),
            bottomNavigationBar: _Footer(
              form: form,
              saving: _saving,
              anyway: _warnings?.isNotEmpty ?? false,
              onSave: () => unawaited(_save()),
            ),
            body: ListView(
              padding: const EdgeInsetsDirectional.all(AppSpace.screen),
              children: [
                for (final h in decor.header) ...[
                  h,
                  const SizedBox(height: 16),
                ],
                OrderCustomerSection(
                  form: form,
                  suggestions: decor.suggestions,
                  wrap: decor.wrapField == null
                      ? null
                      : (w) => decor.wrapField!('customer', w),
                  error: problems.contains(OrderFormProblem.customer)
                      ? l10n.orderNeedCustomer
                      : null,
                ),
                gap,
                OrderLinesSection(
                  form: form,
                  wrapLine: decor.wrapLine,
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
                ...decor.afterItems,
                gap,
                OrderDeliverySection(
                  form: form,
                  presets: widget.presets,
                  wrap: decor.wrapField,
                  dateError: problems.contains(OrderFormProblem.date)
                      ? l10n.orderNeedDate
                      : null,
                ),
                for (final b in decor.beforeMoney) ...[gap, b],
                gap,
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
