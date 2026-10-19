import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/settings/ai_settings.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/domain/preprocess.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/capture/paste` (CAP-05, FE §5.7): paste a message, then "Read order"
/// (or "Continue" to the manual form when AI reading is off). Either way
/// it becomes a draft, so the review screen handles both.
class PasteScreen extends ConsumerStatefulWidget {
  const PasteScreen({super.key});

  @override
  ConsumerState<PasteScreen> createState() => _PasteScreenState();
}

class _PasteScreenState extends ConsumerState<PasteScreen> {
  final _text = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _fromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final t = data?.text?.trim() ?? '';
    if (t.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.pasteClipboardEmpty)),
      );
      return;
    }
    setState(() {
      _text.text = t;
      _error = null;
    });
  }

  Future<void> _read() async {
    final t = _text.text.trim();
    if (t.isEmpty) {
      setState(() => _error = context.l10n.pasteEmpty);
      return;
    }
    setState(() => _busy = true);
    try {
      final d = await ref
          .read(captureDraftRepositoryProvider)
          .addText(t, source: OrderSource.paste);
      if (mounted) context.pushReplacement(Routes.captureReview(d.id));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ai = ref.watch(aiReadingEnabledProvider);
    final count = _text.text.length;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.capturePaste)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          child: ParchiButton(
            label: ai ? l10n.pasteRead : l10n.pasteContinue,
            variant: ParchiButtonVariant.stamp,
            expand: true,
            loading: _busy,
            icon: const Icon(PhosphorIconsRegular.sparkle),
            onPressed: () => unawaited(_read()),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionChip(
              avatar: const Icon(PhosphorIconsRegular.clipboardText, size: 18),
              label: Text(l10n.pasteFromClipboard),
              onPressed: () => unawaited(_fromClipboard()),
            ),
          ),
          const SizedBox(height: AppSpace.s12),
          ParchiInput(
            label: l10n.pasteLabel,
            hint: l10n.capturePasteHint,
            controller: _text,
            error: _error,
            maxLines: 12,
            onChanged: (_) => setState(() => _error = null),
          ),
          const SizedBox(height: AppSpace.s4),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Ltr(
              child: Text(
                l10n.pasteCount(count),
                style: context.type.caption.copyWith(
                  color: count > maxParseChars
                      ? context.tokens.danger
                      : context.tokens.inkMuted,
                ),
              ),
            ),
          ),
          if (count > maxParseChars)
            Text(l10n.reviewTruncated, style: context.type.caption),
        ],
      ),
    );
  }
}
