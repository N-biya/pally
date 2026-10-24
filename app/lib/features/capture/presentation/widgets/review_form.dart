import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/utils/phone.dart';
import 'package:parchi/core/widgets/ai_field.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/features/capture/application/review_seed.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/presentation/widgets/review_panels.dart';
import 'package:parchi/features/capture/presentation/widgets/voice_note_player.dart';
import 'package:parchi/features/customers/application/customer_detail.dart';
import 'package:parchi/features/messages/application/order_messages.dart';
import 'package:parchi/features/messages/presentation/confirmation_snack_bar.dart';
import 'package:parchi/features/orders/application/order_form.dart';
import 'package:parchi/features/orders/application/order_form_saver.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/orders/presentation/widgets/item_picker_sheet.dart';
import 'package:parchi/features/orders/presentation/widgets/order_editor.dart';
import 'package:parchi/features/orders/presentation/widgets/order_money_panel.dart';
import 'package:parchi/features/reminders/reminders_setup.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// The review form (CAP-04, FE §5.8): the order form prefilled from the
/// AI, with confidence highlights, the original message, unmatched items,
/// payment mention and missing info. [seed] null = fill manually, with the
/// raw message pinned on top.
class ReviewForm extends ConsumerStatefulWidget {
  const ReviewForm({
    required this.draft,
    required this.seed,
    required this.menu,
    super.key,
    this.truncated = false,
  });

  final CaptureDraftRow draft;
  final ReviewSeed? seed;
  final Widget menu;
  final bool truncated;

  @override
  ConsumerState<ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends ConsumerState<ReviewForm> {
  // Created once: rebuilds must not reset the seller's edits.
  late final OrderForm form =
      widget.seed?.form ??
      OrderForm(
        defaultDeliveryChargePaisa:
            ref
                .read(currentBusinessProvider)
                .value
                ?.defaultDeliveryChargePaisa ??
            0,
      );

  /// The AI's own lines, captured before the seller adds any; their
  /// hints are index-aligned with [ReviewHints.lines].
  late final List<OrderLine> _initialLines;
  late final List<UnmatchedItem> _unmatched = List.of(
    widget.seed?.hints.unmatched ?? const <UnmatchedItem>[],
  );

  ReviewHints? get hints => widget.seed?.hints;
  bool get _audio => widget.draft.inputType == CaptureInputType.audio;

  @override
  void initState() {
    super.initState();
    _initialLines = List.of(form.lines);
  }

  @override
  void dispose() {
    form.dispose();
    super.dispose();
  }

  String? get _phone =>
      form.customer?.phone ?? Phone.normalize(form.newCustomerPhone);

  Future<void> _resolve(UnmatchedItem item, {required bool custom}) async {
    final line = await ItemPickerSheet.show(
      context,
      prefill: custom
          ? OrderLine(
              name: item.name,
              quantity: item.quantity,
              unitPricePaisa: 0,
              note: item.note,
            )
          : null,
    );
    if (line == null || !mounted) return;
    form.addLine(line);
    setState(() => _unmatched.remove(item));
  }

  AiConfidence _field(String field) {
    final h = hints!;
    return switch (field) {
      'customer' => h.customer,
      'type' => h.type,
      'date' => h.date,
      'time' => h.time,
      'address' => h.address,
      _ => AiConfidence.high,
    };
  }

  Widget _wrapLine(int i, Widget row) {
    final j = _initialLines.indexWhere((l) => identical(l, form.lines[i]));
    final lineHints = hints?.lines ?? const [];
    if (j < 0 || j >= lineHints.length) return row;
    final h = lineHints[j];
    return AiField(
      confidence: h.confidence,
      sourceSnippet: h.source,
      child: row,
    );
  }

  /// "Same as last time" (V2-G-01) once a known customer is picked.
  Widget _sameAsLast() => ListenableBuilder(
    listenable: form,
    builder: (context, _) {
      final id = form.customer?.id;
      if (id == null) return const SizedBox.shrink();
      final last = lastOrderOf(
        ref.watch(customerOrdersProvider(id)).value ?? const [],
      );
      if (last == null) return const SizedBox.shrink();
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: ParchiButton(
          label: context.l10n.orderSameAsLast,
          variant: ParchiButtonVariant.text,
          icon: const Icon(PhosphorIconsRegular.arrowsClockwise),
          onPressed: () {
            form.repeat(last.order, last.items);
            setState(_unmatched.clear);
          },
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final h = hints;
    final raw = _audio ? (h?.transcript ?? '') : (widget.draft.body ?? '');
    return OrderEditor(
      form: form,
      presets: timeWindowPresets(ref.watch(currentBusinessProvider).value),
      title: l10n.reviewTitle,
      actions: [widget.menu],
      decor: EditorDecor(
        header: [
          if (_audio && widget.draft.audioPath != null)
            VoiceNotePlayer(path: widget.draft.audioPath!),
          if (raw.isNotEmpty)
            OriginalMessageCard(
              text: raw,
              isTranscript: _audio,
              truncated: widget.truncated,
            ),
        ],
        suggestions: h?.suggestions ?? const [],
        wrapField: h == null
            ? null
            : (field, child) =>
                  AiField(confidence: _field(field), child: child),
        wrapLine: h == null ? null : _wrapLine,
        afterItems: [
          _sameAsLast(),
          for (final u in _unmatched)
            UnmatchedItemNotice(
              item: u,
              onPick: () => unawaited(_resolve(u, custom: false)),
              onCustom: () => unawaited(_resolve(u, custom: true)),
            ),
        ],
        beforeMoney: [
          if (h != null && h.advanceMentioned)
            ReviewNotice(
              text: l10n.reviewAdvance(_methodLabel(h.advanceMethod, l10n)),
            ),
          if (h != null)
            // Re-evaluated as the seller fills the gaps.
            ListenableBuilder(
              listenable: form,
              builder: (context, _) => MissingInfoNotice(
                missing: [
                  if (form.date == null) 'delivery.date',
                  if (form.windowStart == null) 'delivery.windowStart',
                  if (form.deliveryType == DeliveryType.delivery &&
                      form.address.trim().isEmpty)
                    'delivery.addressText',
                ],
                onAsk: _phone == null
                    ? null
                    : () => unawaited(
                        askCustomerForDetails(
                          ref,
                          phone: _phone,
                          customerName:
                              form.customer?.name ?? form.newCustomerName,
                          customerId: form.customer?.id,
                        ),
                      ),
              ),
            ),
        ],
      ),
      save: (form) => ref
          .read(orderFormSaverProvider)
          .save(
            form,
            source: _audio
                ? OrderSource.whatsappVoice
                : OrderSource.whatsappText,
            rawMessage: raw.isEmpty ? null : raw,
            parseJobId: widget.draft.id,
          ),
      onSaved: (context, saved) {
        unawaited(
          ref
              .read(captureDraftRepositoryProvider)
              .close(widget.draft.id, CaptureDraftStatus.saved),
        );
        unawaited(askNotificationPermissionOnce(ref));
        ScaffoldMessenger.of(context).showSnackBar(
          confirmationSnackBar(context, ref, saved, hasPhone: _phone != null),
        );
        context.pushReplacement(Routes.order(saved.id));
      },
    );
  }

  static String _methodLabel(String? m, AppLocalizations l10n) {
    final method = PaymentMethod.values
        .where((v) => v.dbValue == m)
        .firstOrNull;
    return method == null ? '' : ' (${method.label(l10n)})';
  }
}
