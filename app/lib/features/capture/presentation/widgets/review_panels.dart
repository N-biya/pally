import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/whatsapp_button.dart';
import 'package:parchi/features/capture/application/review_seed.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// The shared message, collapsed to 3 lines (FE §5.8).
class OriginalMessageCard extends StatefulWidget {
  const OriginalMessageCard({
    required this.text,
    super.key,
    this.isTranscript = false,
    this.truncated = false,
  });

  final String text;
  final bool isTranscript;
  final bool truncated;

  @override
  State<OriginalMessageCard> createState() => _OriginalMessageCardState();
}

class _OriginalMessageCardState extends State<OriginalMessageCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    return InkWell(
      onTap: () => setState(() => _open = !_open),
      borderRadius: BorderRadius.circular(AppRadius.slip),
      child: Container(
        padding: const EdgeInsetsDirectional.all(AppSpace.s16),
        decoration: BoxDecoration(
          color: t.paperSunken,
          borderRadius: BorderRadius.circular(AppRadius.slip),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.isTranscript
                        ? l10n.reviewTranscript
                        : l10n.orderOriginal,
                    style: context.type.label,
                  ),
                ),
                Icon(
                  _open
                      ? PhosphorIconsRegular.caretUp
                      : PhosphorIconsRegular.caretDown,
                  size: 18,
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s8),
            Text(
              widget.text,
              maxLines: _open ? null : 3,
              overflow: _open ? null : TextOverflow.ellipsis,
              style: context.type.bodyM,
            ),
            if (widget.truncated) ...[
              const SizedBox(height: AppSpace.s8),
              Text(
                l10n.reviewTruncated,
                style: context.type.caption.copyWith(color: t.inkMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A highlighted warning block with optional actions.
class ReviewNotice extends StatelessWidget {
  const ReviewNotice({
    required this.text,
    super.key,
    this.icon = PhosphorIconsRegular.warning,
    this.actions = const [],
  });

  final String text;
  final IconData icon;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      margin: const EdgeInsetsDirectional.only(top: AppSpace.s8),
      padding: const EdgeInsetsDirectional.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: t.highlight,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: t.onHighlight),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  text,
                  style: context.type.bodyM.copyWith(color: t.onHighlight),
                ),
              ),
            ],
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: AppSpace.s8),
            Wrap(
              spacing: AppSpace.s8,
              runSpacing: AppSpace.s8,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}

/// One AI item not found in the catalog: pick a product or keep it custom.
class UnmatchedItemNotice extends StatelessWidget {
  const UnmatchedItemNotice({
    required this.item,
    required this.onPick,
    required this.onCustom,
    super.key,
  });

  final UnmatchedItem item;
  final VoidCallback onPick;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ReviewNotice(
      text: l10n.reviewNotInMenu(
        item.rawText.isEmpty ? item.name : item.rawText,
      ),
      actions: [
        ParchiButton(
          label: l10n.reviewPickItem,
          variant: ParchiButtonVariant.secondary,
          onPressed: onPick,
        ),
        ParchiButton(
          label: l10n.reviewAddCustom,
          variant: ParchiButtonVariant.text,
          onPressed: onCustom,
        ),
      ],
    );
  }
}

/// "Missing info: delivery time" with "Ask customer" (MSG-03 adds the
/// ask_missing_info template; for now it opens the chat).
class MissingInfoNotice extends StatelessWidget {
  const MissingInfoNotice({
    required this.missing,
    super.key,
    this.onAsk,
  });

  final List<String> missing;
  final VoidCallback? onAsk;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final names = [
      for (final m in missing)
        switch (m) {
          'delivery.date' => l10n.missingDate,
          'delivery.windowStart' => l10n.missingTime,
          'delivery.addressText' => l10n.missingAddress,
          _ => null,
        },
    ].whereType<String>().toSet();
    if (names.isEmpty) return const SizedBox.shrink();
    return ReviewNotice(
      icon: PhosphorIconsRegular.question,
      text: l10n.reviewMissing(names.join(', ')),
      actions: [
        if (onAsk != null)
          WhatsAppButton(label: l10n.reviewAskCustomer, onPressed: onAsk),
      ],
    );
  }
}
