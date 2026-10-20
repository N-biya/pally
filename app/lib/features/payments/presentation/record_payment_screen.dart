import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/utils/money_input.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/orders/presentation/widgets/order_money_panel.dart'
    show PaymentMethodLabel;
import 'package:parchi/features/payments/application/payment_form.dart';
import 'package:parchi/features/payments/presentation/widgets/payment_fields.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/payments/new?orderId=` and `/payments/:id` (PAY-02, FE §5.11).
class RecordPaymentScreen extends ConsumerWidget {
  const RecordPaymentScreen({this.orderId, this.paymentId, super.key});

  final String? orderId;
  final String? paymentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final seed = ref.watch(
      paymentSeedProvider((orderId: orderId, paymentId: paymentId)),
    );
    return switch (seed) {
      AsyncData(value: final s?) => _PaymentEditor(seed: s),
      AsyncData() || AsyncError() => Scaffold(
        appBar: AppBar(title: Text(l10n.payTitle)),
        body: Center(child: Text(l10n.payNotFound)),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

class _PaymentEditor extends ConsumerStatefulWidget {
  const _PaymentEditor({required this.seed});

  final PaymentSeed seed;

  @override
  ConsumerState<_PaymentEditor> createState() => _PaymentEditorState();
}

class _PaymentEditorState extends ConsumerState<_PaymentEditor> {
  late final form = PaymentForm(
    order: widget.seed.order,
    paidPaisa: widget.seed.paidPaisa,
    existing: widget.seed.existing,
  );
  late final _amount = TextEditingController(
    text: form.amountPaisa == 0 ? '' : moneyInputText(form.amountPaisa),
  );
  late final _ref = TextEditingController(text: form.transactionRef);
  late final _note = TextEditingController(text: form.note);
  bool _saving = false;

  @override
  void dispose() {
    form.dispose();
    _amount.dispose();
    _ref.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickWhen() async {
    final local = form.paidAt.toLocal();
    final day = await showDatePicker(
      context: context,
      initialDate: local,
      firstDate: DateTime(local.year - 1),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(local),
    );
    if (!mounted) return;
    final t = time ?? TimeOfDay.fromDateTime(local);
    form
      ..paidAt = DateTime(
        day.year,
        day.month,
        day.day,
        t.hour,
        t.minute,
      ).toUtc()
      ..touch();
  }

  /// PAY-3: a reused transaction ID needs an explicit "Save anyway".
  Future<bool> _duplicateOk() async {
    final repo = ref.read(paymentRepositoryProvider);
    final dup = await repo.findByTransactionRef(
      form.transactionRef,
      excludeId: form.id,
    );
    if (dup == null || !mounted) return true;
    final other = await ref.read(orderRepositoryProvider).getById(dup.orderId);
    if (!mounted) return false;
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(l10n.payDuplicateTitle),
        content: Text(
          l10n.payDuplicateBody(
            other?.orderNumber ?? 0,
            formatMoney(dup.amountPaisa),
            formatDate(dup.paidAt, l10n.localeName),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.paySaveAnyway),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _save() async {
    form
      ..showErrors = true
      ..touch();
    if (!form.isValid || _saving) return;
    setState(() => _saving = true);
    try {
      if (!await _duplicateOk()) return;
      await ref
          .read(paymentRepositoryProvider)
          .upsert(form.build(now: DateTime.now().toUtc()));
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.paySaved)));
      context.pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final ok = await ConfirmDestructiveSheet.show(
      context,
      title: l10n.payDeleteTitle,
      message: l10n.payDeleteBody,
    );
    if (!ok || !mounted) return;
    await ref.read(paymentRepositoryProvider).softDelete(form.id);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.payDeleted)));
    context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: AppSpace.s16);
    return ListenableBuilder(
      listenable: form,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(form.isEdit ? l10n.payEditTitle : l10n.payTitle),
          actions: [
            if (form.isEdit)
              IconButton(
                tooltip: l10n.delete,
                icon: const Icon(PhosphorIconsRegular.trash),
                onPressed: () => unawaited(_delete()),
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          children: [
            PaymentOrderSummary(form: form),
            gap,
            PaymentAmountField(form: form, controller: _amount),
            gap,
            PaymentChoice<PaymentMethod>(
              label: l10n.payMethod,
              values: PaymentMethod.values,
              selected: form.method,
              labelOf: (m) => m.label(l10n),
              iconOf: methodIcon,
              onSelected: (m) => form
                ..method = m
                ..touch(),
            ),
            gap,
            PaymentChoice<PaymentKind>(
              label: l10n.payKind,
              values: PaymentKind.values,
              selected: form.kind,
              labelOf: (k) => k.label(l10n),
              onSelected: (k) => form
                ..kind = k
                ..touch(),
            ),
            gap,
            OutlinedButton.icon(
              icon: const Icon(PhosphorIconsRegular.calendarBlank),
              label: Text(
                '${l10n.payWhen}: '
                '${relativeDayLabel(form.paidAt, l10n)}, '
                '${formatTime(form.paidAt, l10n.localeName)}',
              ),
              onPressed: () => unawaited(_pickWhen()),
            ),
            gap,
            ParchiInput(
              label: l10n.payTransactionId,
              controller: _ref,
              forceLtr: true,
              onChanged: (v) => form.transactionRef = v,
            ),
            gap,
            ParchiInput(
              label: l10n.payNote,
              controller: _note,
              maxLines: 2,
              onChanged: (v) => form.note = v,
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsetsDirectional.all(AppSpace.screen),
            child: ParchiButton(
              label: l10n.paySave,
              icon: const Icon(PhosphorIconsBold.check),
              onPressed: _saving ? null : () => unawaited(_save()),
            ),
          ),
        ),
      ),
    );
  }
}
