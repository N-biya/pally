import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/data/order_repositories.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/core/models/transaction_ref.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/utils/money_input.dart';
import 'package:parchi/core/widgets/ai_field.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/orders/presentation/widgets/order_money_panel.dart'
    show PaymentMethodLabel;
import 'package:parchi/features/payments/application/payment_form.dart';
import 'package:parchi/features/payments/data/proof_images.dart';
import 'package:parchi/features/payments/domain/ocr/payment_ocr.dart';
import 'package:parchi/features/payments/presentation/proof_order_chooser.dart';
import 'package:parchi/features/payments/presentation/widgets/duplicate_payment_sheet.dart';
import 'package:parchi/features/payments/presentation/widgets/payment_fields.dart';
import 'package:parchi/features/payments/presentation/widgets/payment_proof_section.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/payments/new?orderId=` and `/payments/:id` (PAY-02, FE §5.11).
class RecordPaymentScreen extends ConsumerWidget {
  const RecordPaymentScreen({
    this.orderId,
    this.paymentId,
    this.draftImage,
    super.key,
  });

  final String? orderId;
  final String? paymentId;

  /// A payment screenshot shared into Parchi (CAP-01 → PAY-04).
  final String? draftImage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final image = draftImage;
    if (orderId == null && paymentId == null && image != null) {
      return ProofOrderChooser(image: image);
    }
    final seed = ref.watch(
      paymentSeedProvider((orderId: orderId, paymentId: paymentId)),
    );
    return switch (seed) {
      AsyncData(value: final s?) => _PaymentEditor(seed: s, sharedImage: image),
      AsyncData() || AsyncError() => Scaffold(
        appBar: AppBar(title: Text(l10n.payTitle)),
        body: Center(child: Text(l10n.payNotFound)),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

class _PaymentEditor extends ConsumerStatefulWidget {
  const _PaymentEditor({required this.seed, this.sharedImage});

  final PaymentSeed seed;
  final String? sharedImage;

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
  late final String? _initialProof = form.proofPath;
  bool _saving = false;
  bool _saved = false;

  @override
  void dispose() {
    // A screenshot attached here but never saved is not kept.
    final proof = form.proofPath;
    if (!_saved && proof != null && proof != _initialProof) {
      unawaited(ref.read(proofImagesProvider).discard(proof));
    }
    form.dispose();
    _amount.dispose();
    _ref.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickWhen() async {
    final when = await pickPaymentTime(context, form.paidAt);
    if (when == null || !mounted) return;
    form
      ..paidAt = when
      ..touch();
  }

  /// PAY-7: a transaction ID already used in the business blocks saving.
  /// True when it's free; otherwise shows the payment that has it.
  Future<bool> _idIsFree() async {
    final dup = await ref
        .read(paymentRepositoryProvider)
        .findByTransactionRef(form.transactionRef, excludeId: form.id);
    if (dup == null) return true;
    if (mounted) await _showDuplicate(dup);
    return false;
  }

  Future<void> _showDuplicate(Payment dup) async {
    final other = await ref.read(orderRepositoryProvider).getById(dup.orderId);
    if (!mounted) return;
    final choice = await showDuplicatePayment(
      context,
      duplicate: dup,
      orderNumber: other?.orderNumber ?? 0,
    );
    if (choice == DuplicateChoice.openExisting && mounted) {
      unawaited(context.push(Routes.order(dup.orderId)));
    }
  }

  /// The screenshot filled the form: show its values in the text fields.
  void _fromScreenshot() {
    _amount.text = form.amountPaisa == 0
        ? ''
        : moneyInputText(form.amountPaisa);
    _ref.text = form.transactionRef;
  }

  /// OCR-filled fields get the review highlight until edited.
  Widget _ai(OcrValue<Object>? value, Widget child, {Listenable? edit}) =>
      value == null
      ? child
      : AiField(
          confidence: switch (value.confidence) {
            OcrConfidence.high => AiConfidence.high,
            OcrConfidence.medium => AiConfidence.medium,
            OcrConfidence.low => AiConfidence.low,
          },
          sourceSnippet: value.source,
          editSignal: edit,
          child: child,
        );

  Future<void> _save() async {
    form
      ..showErrors = true
      ..touch();
    if (!form.isValid || _saving) return;
    setState(() => _saving = true);
    try {
      if (!await _idIsFree()) return;
      try {
        await ref
            .read(paymentRepositoryProvider)
            .upsert(form.build(now: DateTime.now().toUtc()));
      } on DuplicateTransactionRefException catch (e) {
        // Saved elsewhere between the check and the save.
        final dup = await ref
            .read(paymentRepositoryProvider)
            .getById(e.existingPaymentId);
        if (dup != null && mounted) await _showDuplicate(dup);
        return;
      }
      _saved = true;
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
            PaymentProofSection(
              form: form,
              sharedImage: widget.sharedImage,
              onRead: _fromScreenshot,
            ),
            gap,
            _ai(
              form.detected?.amountPaisa,
              PaymentAmountField(form: form, controller: _amount),
              edit: _amount,
            ),
            gap,
            _ai(
              form.detected?.method,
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
            _ai(
              form.detected?.paidAt,
              OutlinedButton.icon(
                icon: const Icon(PhosphorIconsRegular.calendarBlank),
                label: Text(
                  '${l10n.payWhen}: '
                  '${relativeDayLabel(form.paidAt, l10n)}, '
                  '${formatTime(form.paidAt, l10n.localeName)}',
                ),
                onPressed: () => unawaited(_pickWhen()),
              ),
            ),
            gap,
            _ai(
              form.detected?.transactionRef,
              ParchiInput(
                label: l10n.payTransactionId,
                controller: _ref,
                forceLtr: true,
                onChanged: (v) => form.transactionRef = v,
              ),
              edit: _ref,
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
