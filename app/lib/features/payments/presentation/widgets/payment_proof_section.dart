import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/sync/sync_remote.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/features/orders/presentation/widgets/order_money_panel.dart'
    show PaymentMethodLabel;
import 'package:parchi/features/payments/application/payment_form.dart';
import 'package:parchi/features/payments/data/payment_text_reader.dart';
import 'package:parchi/features/payments/data/proof_images.dart';
import 'package:parchi/features/payments/domain/ocr/payment_ocr.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// "Add screenshot" → stored, read on the device, fields filled (PAY-04).
class PaymentProofSection extends ConsumerStatefulWidget {
  const PaymentProofSection({
    required this.form,
    required this.onRead,
    this.sharedImage,
    super.key,
  });

  final PaymentForm form;

  /// Called after the screenshot filled the form (to refresh text fields).
  final VoidCallback onRead;

  /// A screenshot shared into Parchi: attached at once.
  final String? sharedImage;

  @override
  ConsumerState<PaymentProofSection> createState() =>
      _PaymentProofSectionState();
}

class _PaymentProofSectionState extends ConsumerState<PaymentProofSection> {
  bool _reading = false;

  PaymentForm get form => widget.form;

  @override
  void initState() {
    super.initState();
    final shared = widget.sharedImage;
    if (shared != null && form.proofPath == null) {
      unawaited(
        _attach(() async {
          final images = ref.read(proofImagesProvider);
          final stored = await images.store(shared);
          // The share's copy lives in the cache; the proof is kept instead.
          await images.discard(shared);
          return stored;
        }),
      );
    }
  }

  Future<void> _choose() async {
    final l10n = context.l10n;
    final camera = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(PhosphorIconsRegular.images),
              title: Text(l10n.payFromGallery),
              onTap: () => Navigator.pop(context, false),
            ),
            ListTile(
              leading: const Icon(PhosphorIconsRegular.camera),
              title: Text(l10n.payFromCamera),
              onTap: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ),
    );
    if (camera == null || !mounted) return;
    await _attach(() => ref.read(proofImagesProvider).pick(camera: camera));
  }

  Future<void> _attach(Future<String?> Function() obtain) async {
    setState(() => _reading = true);
    try {
      final path = await obtain();
      if (path == null || !mounted) return;
      final old = form.proofPath;
      form.proofPath = path;
      if (old != null && old != path) {
        unawaited(ref.read(proofImagesProvider).discard(old));
      }
      final text = await ref.read(paymentTextReaderProvider)(path);
      if (!mounted) return;
      form.applyOcr(parsePaymentText(text), text);
      widget.onRead();
    } on Object {
      // Unreadable image: keep what we have; the seller fills the fields.
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  void _remove() {
    final path = form.proofPath;
    // Only files on this phone; an uploaded proof's storage key is relative.
    if (path != null && (path.startsWith('/') || File(path).isAbsolute)) {
      unawaited(ref.read(proofImagesProvider).discard(path));
    }
    form.clearProof();
  }

  String _summary(PaymentOcr r, AppLocalizations l10n) => [
    if (r.method case final m?) m.value.label(l10n),
    if (r.amountPaisa case final a?) formatMoney(a.value),
    if (r.transactionRef case final t?) l10n.payTid(t.value),
  ].join(' · ');

  static Widget _placeholder(AppTokens t) => ColoredBox(
    color: t.paperSunken,
    child: Icon(PhosphorIconsRegular.receipt, color: t.inkMuted),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    final path = form.proofPath;
    final local = path != null && File(path).existsSync();
    if (_reading) {
      return Row(
        children: [
          const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: AppSpace.s12),
          Text(l10n.payReading, style: context.type.bodyM),
        ],
      );
    }
    if (path == null) {
      return OutlinedButton.icon(
        icon: const Icon(PhosphorIconsRegular.receipt),
        label: Text(l10n.payAddScreenshot),
        onPressed: () => unawaited(_choose()),
      );
    }
    final detected = form.detected;
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          child: SizedBox.square(
            dimension: 64,
            child: local
                ? Image.file(File(path), fit: BoxFit.cover)
                : switch (ref.watch(proofUrlProvider(path))) {
                    AsyncData(value: final url) => Image.network(
                      url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _placeholder(t),
                    ),
                    _ => _placeholder(t),
                  },
          ),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Text(
            detected == null
                ? l10n.payScreenshot
                : detected.isEmpty
                ? l10n.payDetectedNothing
                : l10n.payDetected(_summary(detected, l10n)),
            style: context.type.bodyM,
          ),
        ),
        IconButton(
          tooltip: l10n.payRemoveScreenshot,
          icon: const Icon(PhosphorIconsRegular.x),
          onPressed: _remove,
        ),
      ],
    );
  }
}
