import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/messaging.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/whatsapp_button.dart';
import 'package:parchi/features/messages/application/order_messages.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/presentation/widgets/order_detail_panels.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

extension TemplateKindLabel on TemplateKind {
  String label(AppLocalizations l10n) => switch (this) {
    TemplateKind.confirmation => l10n.msgKindConfirmation,
    TemplateKind.askMissingInfo => l10n.msgKindAsk,
    TemplateKind.paymentReminder => l10n.msgKindPayment,
    TemplateKind.ready => l10n.msgKindReady,
    TemplateKind.outForDelivery => l10n.msgKindOnTheWay,
    TemplateKind.thankYou => l10n.msgKindThanks,
    TemplateKind.winBack => l10n.msgKindWinBack,
    TemplateKind.custom => l10n.msgKindCustom,
  };
}

String languageLabel(String language, AppLocalizations l10n) =>
    switch (language) {
      'ur' => l10n.msgLangUr,
      'ur_roman' => l10n.msgLangRoman,
      _ => l10n.msgLangEn,
    };

/// Order detail "Messages" (MSG-03, FE §5.6): the suggested next message,
/// all templates, and what was sent.
class OrderMessagesPanel extends ConsumerWidget {
  const OrderMessagesPanel({required this.entry, super.key});

  final OrderEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final o = entry.order;
    final kind = suggestedKind(o, paidPaisa: entry.view.paidPaisa);
    final log = ref.watch(orderMessageLogProvider(o.id)).value ?? const [];
    return DetailPanel(
      title: l10n.orderMessages,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (kind != null)
            WhatsAppButton(
              label: l10n.msgSuggested(kind.label(l10n)),
              onPressed: () => unawaited(_send(context, ref, kind: kind)),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(PhosphorIconsRegular.chatsCircle),
              label: Text(l10n.msgAll),
              onPressed: () => unawaited(_pickAndSend(context, ref)),
            ),
          ),
          if (log.isEmpty)
            Text(l10n.msgNoneSent, style: context.type.caption)
          else
            for (final e in log)
              Text(
                l10n.msgSentAt(
                  e.templateKind?.label(l10n) ?? l10n.msgKindCustom,
                  '${relativeDayLabel(e.openedAt, l10n)}, '
                  '${formatTime(e.openedAt, l10n.localeName)}',
                ),
                style: context.type.caption,
              ),
        ],
      ),
    );
  }

  Future<void> _send(
    BuildContext context,
    WidgetRef ref, {
    TemplateKind? kind,
    MessageTemplate? template,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final ok = await sendOrderMessage(
      ref,
      orderId: entry.order.id,
      kind: kind,
      template: template,
    );
    if (!ok) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.msgNoTemplates)));
    }
  }

  Future<void> _pickAndSend(BuildContext context, WidgetRef ref) async {
    final t = await TemplatePickerSheet.show(context);
    if (t == null || !context.mounted) return;
    await _send(context, ref, template: t);
  }
}

/// Every template in the chosen language (chips switch and remember it),
/// with a preview; tapping one returns it.
class TemplatePickerSheet extends ConsumerWidget {
  const TemplatePickerSheet({super.key});

  static Future<MessageTemplate?> show(BuildContext context) =>
      showModalBottomSheet<MessageTemplate>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const TemplatePickerSheet(),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final language = ref.watch(messageLanguageProvider);
    final all = ref.watch(templatesProvider).value ?? const [];
    final shown = [
      for (final t in all)
        if (t.language == language) t,
    ];
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          children: [
            Text(l10n.msgAll, style: context.type.titleL),
            const SizedBox(height: AppSpace.s8),
            Wrap(
              spacing: AppSpace.s8,
              children: [
                for (final lang in templateLanguages)
                  ChoiceChip(
                    label: Text(languageLabel(lang, l10n)),
                    selected: lang == language,
                    onSelected: (_) => unawaited(
                      ref.read(messageLanguageProvider.notifier).set(lang),
                    ),
                  ),
              ],
            ),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: AppSpace.s16),
                child: Text(l10n.msgNoTemplates, style: context.type.bodyM),
              ),
            for (final t in shown)
              ListTile(
                contentPadding: EdgeInsetsDirectional.zero,
                title: Text(t.title),
                subtitle: Text(
                  t.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.of(context).pop(t),
              ),
          ],
        ),
      ),
    );
  }
}
