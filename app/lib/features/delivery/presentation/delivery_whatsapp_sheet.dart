import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/features/messages/application/order_messages.dart';
import 'package:parchi/features/messages/presentation/order_messages_panel.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// WhatsApp from the delivery list: pick a ready message (filled from the
/// seller's templates) or just open the chat.
Future<void> showDeliveryWhatsApp(
  BuildContext context,
  WidgetRef ref, {
  required String orderId,
  required String phone,
  required bool delivered,
  required bool owes,
}) async {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final kinds = [
    if (!delivered) TemplateKind.outForDelivery,
    if (owes) TemplateKind.paymentReminder,
    if (delivered) TemplateKind.thankYou,
  ];
  final pick = await showModalBottomSheet<TemplateKind?>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final k in kinds)
            ListTile(
              leading: const Icon(PhosphorIconsRegular.chatText),
              title: Text(k.label(l10n)),
              onTap: () => Navigator.of(sheet).pop(k),
            ),
          ListTile(
            leading: const Icon(PhosphorIconsRegular.whatsappLogo),
            title: Text(l10n.dlvJustChat),
            onTap: () => Navigator.of(sheet).pop(TemplateKind.custom),
          ),
        ],
      ),
    ),
  );
  if (pick == null) return;
  if (pick == TemplateKind.custom) {
    unawaited(ref.read(contactLauncherProvider).whatsApp(phone));
    return;
  }
  final ok = await sendOrderMessage(ref, orderId: orderId, kind: pick);
  if (!ok) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.msgNoTemplates)));
  }
}
