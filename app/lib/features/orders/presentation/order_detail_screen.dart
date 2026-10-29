import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:parchi/core/widgets/whatsapp_button.dart';
import 'package:parchi/features/capture/application/review_seed.dart';
import 'package:parchi/features/capture/presentation/widgets/voice_note_player.dart';
import 'package:parchi/features/messages/application/order_messages.dart';
import 'package:parchi/features/messages/presentation/order_messages_panel.dart';
import 'package:parchi/features/orders/application/order_detail.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/data/order_service.dart';
import 'package:parchi/features/orders/domain/order_status_flow.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';
import 'package:parchi/features/orders/presentation/widgets/order_actions.dart';
import 'package:parchi/features/orders/presentation/widgets/order_detail_panels.dart';
import 'package:parchi/features/orders/presentation/widgets/order_money_panel.dart';
import 'package:parchi/features/orders/presentation/widgets/status_rail.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/orders/:id` (ORD-05, FE §5.6).
class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({required this.orderId, super.key, this.now});

  final String orderId;
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return switch (ref.watch(orderEntryProvider(orderId))) {
      AsyncData(value: final e?) => _Detail(
        entry: e,
        payments: ref.watch(orderPaymentsProvider(orderId)).value ?? const [],
        now: now,
      ),
      AsyncData() => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.orderNotFound)),
      ),
      AsyncError() => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.authErrUnknown)),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

enum _Menu { edit, duplicate, cancel, delete }

class _Detail extends ConsumerWidget {
  const _Detail({required this.entry, required this.payments, this.now});

  final OrderEntry entry;
  final List<Payment> payments;
  final DateTime? now;

  Future<void> _menu(BuildContext context, WidgetRef ref, _Menu m) async {
    final o = entry.order;
    switch (m) {
      case _Menu.edit:
        unawaited(context.push(Routes.editOrder(o.id)));
      case _Menu.duplicate:
        await OrderActions.duplicate(context, ref, o);
      case _Menu.cancel:
        await OrderActions.cancel(context, ref, o);
      case _Menu.delete:
        final l10n = context.l10n;
        final messenger = ScaffoldMessenger.of(context);
        final ok = await ConfirmDestructiveSheet.show(
          context,
          title: l10n.orderDeleteTitle,
          message: l10n.orderDeleteBody,
          confirmLabel: l10n.orderDelete,
        );
        if (!ok || !context.mounted) return;
        await ref.read(orderServiceProvider).delete(o.id);
        messenger.showSnackBar(SnackBar(content: Text(l10n.orderDeleted)));
        if (context.mounted) context.go(Routes.orders);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final o = entry.order;
    final launcher = ref.watch(contactLauncherProvider);
    final open =
        o.status != OrderStatus.cancelled && o.status != OrderStatus.delivered;
    const gap = SizedBox(height: AppSpace.s16);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.orderDetailTitle(o.orderNumber)),
        actions: [
          PopupMenuButton<_Menu>(
            tooltip: l10n.orderMore,
            icon: const Icon(PhosphorIconsRegular.dotsThreeVertical),
            onSelected: (m) => unawaited(_menu(context, ref, m)),
            itemBuilder: (_) => [
              PopupMenuItem(value: _Menu.edit, child: Text(l10n.orderEdit)),
              PopupMenuItem(
                value: _Menu.duplicate,
                child: Text(l10n.orderDuplicate),
              ),
              if (open)
                PopupMenuItem(
                  value: _Menu.cancel,
                  child: Text(l10n.orderCancel),
                ),
              PopupMenuItem(value: _Menu.delete, child: Text(l10n.orderDelete)),
            ],
          ),
        ],
      ),
      bottomNavigationBar: _Footer(entry: entry, launcher: launcher),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          ParchiSlip(
            variant: SlipVariant.full,
            data: slipFromOrder(
              entry.view,
              customerName: entry.customer?.name ?? l10n.orderNoCustomer,
              place: o.addressText,
              now: now,
            ),
          ),
          gap,
          if (o.status == OrderStatus.cancelled)
            Row(
              children: [
                const StatusStamp(OrderStatus.cancelled),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Text(
                    l10n.orderCancelledBecause(o.cancelledReason ?? ''),
                    style: context.type.bodyM,
                  ),
                ),
              ],
            )
          else
            StatusRail(
              order: o,
              onAdvance: () => unawaited(OrderActions.advance(context, ref, o)),
            ),
          gap,
          ItemsPanel(entry: entry),
          gap,
          DeliveryPanel(entry: entry, launcher: launcher),
          gap,
          MoneyPanel(entry: entry, payments: payments),
          gap,
          OrderMessagesPanel(entry: entry),
          if (o.source == OrderSource.whatsappVoice && o.parseJobId != null)
            if (ref.watch(draftAudioPathProvider(o.parseJobId!)).value
                case final path?) ...[
              gap,
              VoiceNotePlayer(path: path),
            ],
          if ((o.rawMessage ?? '').isNotEmpty) ...[
            gap,
            OriginalMessagePanel(text: o.rawMessage!),
          ],
        ],
      ),
    );
  }
}

/// Sticky footer: WhatsApp the customer, and the one stamp action.
class _Footer extends ConsumerWidget {
  const _Footer({required this.entry, required this.launcher});

  final OrderEntry entry;
  final ContactLauncher launcher;

  /// Opens the chat with the message this status calls for already typed
  /// (logged like any message); a plain chat only if there's none.
  Future<void> _whatsApp(WidgetRef ref, String phone) async {
    final kind = suggestedKind(entry.order, paidPaisa: entry.view.paidPaisa);
    var sent = false;
    try {
      sent =
          kind != null &&
          await sendOrderMessage(ref, orderId: entry.order.id, kind: kind);
    } on Object {
      // Never leave the button dead: fall back to the plain chat.
    }
    if (!sent) await launcher.whatsApp(phone);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final phone = entry.customer?.phone;
    final next = OrderStatusFlow.nextFor(entry.order);
    if (phone == null && next == null) return const SizedBox.shrink();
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
              if (phone != null)
                Expanded(
                  child: WhatsAppButton(
                    expand: true,
                    onPressed: () => unawaited(_whatsApp(ref, phone)),
                  ),
                ),
              if (phone != null && next != null)
                const SizedBox(width: AppSpace.s12),
              if (next != null)
                Expanded(
                  child: ParchiButton(
                    label: l10n.orderMarkAs(next.label(l10n)),
                    variant: ParchiButtonVariant.stamp,
                    expand: true,
                    icon: const Icon(PhosphorIconsRegular.stamp),
                    onPressed: () => unawaited(
                      OrderActions.advance(context, ref, entry.order),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
