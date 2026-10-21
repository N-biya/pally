import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/features/messages/application/order_messages.dart';

/// "Order #1024 saved" with "Send confirmation" (PRD MSG-6: after saving,
/// suggest the confirmation message) when the customer has a phone.
SnackBar confirmationSnackBar(
  BuildContext context,
  WidgetRef ref,
  Order saved, {
  required bool hasPhone,
}) {
  final l10n = context.l10n;
  return SnackBar(
    content: Text(l10n.orderSaved(saved.orderNumber)),
    persist: false,
    action: hasPhone
        ? SnackBarAction(
            label: l10n.reviewSendConfirmation,
            onPressed: () => unawaited(
              sendOrderMessage(
                ref,
                orderId: saved.id,
                kind: TemplateKind.confirmation,
              ),
            ),
          )
        : null,
  );
}
