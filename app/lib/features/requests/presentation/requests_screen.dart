import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/features/requests/data/order_requests.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/requests` (WEB-06, FE §12.2): order requests from the order page;
/// accept (becomes a normal order) or decline with a reason.
class RequestsScreen extends ConsumerWidget {
  const RequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final requests = ref.watch(pendingRequestsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.reqTitle)),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(pendingRequestsProvider.future),
        child: switch (requests) {
          AsyncData(value: final list) when list.isEmpty => ListView(
            children: [
              EmptyState(
                icon: PhosphorIconsRegular.tray,
                headline: l10n.reqEmptyTitle,
                message: l10n.reqEmptyBody,
              ),
            ],
          ),
          AsyncData(value: final list) => ListView(
            padding: const EdgeInsetsDirectional.all(AppSpace.screen),
            children: [for (final r in list) _RequestCard(request: r)],
          ),
          AsyncError() => ListView(
            children: [
              EmptyState(
                icon: PhosphorIconsRegular.wifiSlash,
                headline: l10n.reqOffline,
                message: l10n.reqOfflineBody,
              ),
            ],
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _RequestCard extends ConsumerStatefulWidget {
  const _RequestCard({required this.request});

  final OrderRequest request;

  @override
  ConsumerState<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends ConsumerState<_RequestCard> {
  bool _busy = false;

  OrderRequest get r => widget.request;

  Future<void> _accept() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final order = await ref.read(requestAcceptorProvider).accept(r);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            order == null
                ? l10n.reqAlreadyHandled
                : l10n.reqAccepted(order.orderNumber),
          ),
        ),
      );
      // go, not push: the order lives in the Orders tab, and pushing a tab
      // route over this root-level screen trips a navigator key assertion.
      if (order != null && mounted) context.go(Routes.order(order.id));
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(l10n.reqOffline)));
    }
    ref.invalidate(pendingRequestsProvider);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _decline() async {
    final l10n = context.l10n;
    final reasons = [
      l10n.reqReasonFull,
      l10n.reqReasonArea,
      l10n.reqReasonUnavailable,
      l10n.reqReasonSpam,
    ];
    final reason = await showModalBottomSheet<String>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final x in reasons)
              ListTile(
                title: Text(x),
                onTap: () => Navigator.of(sheet).pop(x),
              ),
          ],
        ),
      ),
    );
    if (reason == null) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(orderRequestsApiProvider)
          .resolve(
            r.id,
            reason == l10n.reqReasonSpam ? 'spam' : 'declined',
            reason: reason,
          );
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.reqOffline)));
      }
    }
    ref.invalidate(pendingRequestsProvider);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _openProof() async {
    final url = await ref.read(orderRequestsApiProvider).proofUrl(r.proofPath!);
    await ref.read(contactLauncherProvider).openUrl(url);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    return Card(
      margin: const EdgeInsetsDirectional.only(bottom: AppSpace.s12),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(AppSpace.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${l10n.reqStamp} #${r.number} · ${r.customerName}',
              style: context.type.titleM,
            ),
            Ltr(child: Text(r.customerPhone, style: context.type.caption)),
            Text(
              '${formatDate(r.deliveryDate, l10n.localeName)} · '
              '${r.deliveryType == DeliveryType.delivery ? l10n.reqDelivery : l10n.reqPickup}',
            ),
            if (r.address != null) Text(r.address!),
            const SizedBox(height: AppSpace.s8),
            for (final l in r.lines)
              Text(
                '${l.qty} × ${l.name}${l.variantName == null ? '' : ' (${l.variantName})'}'
                '${l.note == null ? '' : ' · ${l.note}'}',
              ),
            if (r.note != null)
              Text(
                r.note!,
                style: context.type.caption.copyWith(color: t.inkMuted),
              ),
            Row(
              children: [
                Expanded(child: Text(l10n.orderTotal)),
                MoneyText(r.totalPaisa),
              ],
            ),
            if (r.claimedPaisa != null || r.proofPath != null)
              TextButton.icon(
                onPressed: r.proofPath == null
                    ? null
                    : () => unawaited(_openProof()),
                icon: const Icon(PhosphorIconsRegular.receipt),
                label: Text(
                  l10n.reqClaimed(
                    r.claimedPaisa == null ? '' : formatMoney(r.claimedPaisa!),
                  ),
                ),
              ),
            const SizedBox(height: AppSpace.s8),
            Row(
              children: [
                Expanded(
                  child: ParchiButton(
                    label: l10n.reqDecline,
                    variant: ParchiButtonVariant.secondary,
                    onPressed: _busy ? null : () => unawaited(_decline()),
                  ),
                ),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: ParchiButton(
                    label: l10n.reqAccept,
                    variant: ParchiButtonVariant.stamp,
                    loading: _busy,
                    onPressed: _busy ? null : () => unawaited(_accept()),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
