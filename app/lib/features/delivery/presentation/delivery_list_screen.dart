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
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/day_strip.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:parchi/features/delivery/application/delivery_list.dart';
import 'package:parchi/features/delivery/presentation/delivery_whatsapp_sheet.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/today/application/today.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/today/delivery/:date` (DLV-01, FE §5.13): the day's deliveries by
/// window, then pickups, with what to collect and quick contact buttons.
class DeliveryListScreen extends ConsumerStatefulWidget {
  const DeliveryListScreen({
    required this.day,
    this.onDelivered,
    this.footer,
    this.now,
    super.key,
  });

  /// Karachi day as UTC midnight.
  final DateTime day;

  /// Fixed clock for tests (the day strip's "Today").
  final DateTime? now;

  /// "✓ Delivered" for an order (DLV-02); hidden when null.
  final void Function(BuildContext context, WidgetRef ref, OrderEntry order)?
  onDelivered;

  /// Bottom bar (DLV-03 send to rider), given the day's sections.
  final Widget Function(DateTime day, List<DeliverySection> sections)? footer;

  @override
  ConsumerState<DeliveryListScreen> createState() => _State();
}

class _State extends ConsumerState<DeliveryListScreen> {
  late DateTime _day = widget.day;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final all = ref.watch(orderEntriesProvider).value ?? const [];
    final day = ordersForDay(all, _day);
    final sections = deliverySections(day);
    final glance = glanceFor(day);
    final footer = widget.footer;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.dlvTitle),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(92),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s8),
            child: DayStrip(
              selected: _day,
              today: widget.now,
              onSelected: (d) => setState(() => _day = d),
            ),
          ),
        ),
      ),
      body: sections.isEmpty
          ? Center(
              child: SingleChildScrollView(
                child: EmptyState(
                  illustration: const AppIllustration(Illustration.emptyToday),
                  headline: l10n.dlvEmpty,
                  message: l10n.dlvEmptyBody,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsetsDirectional.all(AppSpace.screen),
              children: [
                Text(
                  '${l10n.glanceDeliveries(glance.deliveries)} · '
                  '${l10n.glanceToCollect(formatMoney(glance.toCollectPaisa))}',
                  style: context.type.numM,
                ),
                for (final s in sections) ...[
                  SectionHeader(
                    s.pickup
                        ? l10n.dlvPickup
                        : s.anyTime
                        ? l10n.dlvAnyTime
                        : formatWindowMinutes(s.start!, s.end, l10n.localeName),
                  ),
                  for (final e in s.orders)
                    DeliveryRow(
                      entry: e,
                      onDelivered: widget.onDelivered == null
                          ? null
                          : () => widget.onDelivered!(context, ref, e),
                    ),
                ],
              ],
            ),
      bottomNavigationBar: footer == null || sections.isEmpty
          ? null
          : footer(_day, sections),
    );
  }
}

/// Order #, customer, address, window, amount to collect (stamp tone when
/// owed), and Map / Call / WhatsApp / Delivered.
class DeliveryRow extends ConsumerWidget {
  const DeliveryRow({required this.entry, this.onDelivered, super.key});

  final OrderEntry entry;
  final VoidCallback? onDelivered;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final t = context.tokens;
    final o = entry.order;
    final phone = entry.customer?.phone;
    final maps = mapsLinkFor(entry);
    final launcher = ref.watch(contactLauncherProvider);
    final collect = toCollect(entry);
    final delivered = o.status == OrderStatus.delivered;
    final window = o.windowStart == null
        ? null
        : formatWindowMinutes(o.windowStart!, o.windowEnd, l10n.localeName);
    Widget action(IconData icon, String label, VoidCallback onTap) =>
        TextButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 18),
          label: Text(label),
        );
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s8),
      child: Material(
        color: t.paperRaised,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: t.rule),
          borderRadius: BorderRadius.circular(AppRadius.slip),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.slip),
          onTap: () => unawaited(context.push(Routes.order(o.id))),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(AppSpace.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '#${o.orderNumber}  ${entry.customerName}',
                        style: context.type.titleM,
                      ),
                    ),
                    if (delivered)
                      const StatusStamp(OrderStatus.delivered)
                    else
                      MoneyText(
                        collect,
                        tone: collect > 0 ? MoneyTone.due : MoneyTone.paid,
                      ),
                  ],
                ),
                if (o.addressText?.trim().isNotEmpty ?? false)
                  Text(
                    o.addressText!.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodyM,
                  ),
                if (window != null)
                  Text(
                    window,
                    style: context.type.caption.copyWith(color: t.inkMuted),
                  ),
                Wrap(
                  spacing: AppSpace.s4,
                  children: [
                    if (maps != null)
                      action(
                        PhosphorIconsRegular.mapPin,
                        l10n.dlvMap,
                        () => unawaited(launcher.openUrl(maps)),
                      ),
                    if (phone != null) ...[
                      action(
                        PhosphorIconsRegular.phone,
                        l10n.dlvCall,
                        () => unawaited(launcher.call(phone)),
                      ),
                      action(
                        PhosphorIconsRegular.whatsappLogo,
                        l10n.dlvWhatsApp,
                        () => unawaited(
                          showDeliveryWhatsApp(
                            context,
                            ref,
                            orderId: o.id,
                            phone: phone,
                            delivered: delivered,
                            owes: collect > 0,
                          ),
                        ),
                      ),
                    ],
                    if (!delivered && onDelivered != null)
                      action(
                        PhosphorIconsBold.check,
                        l10n.dlvDelivered,
                        onDelivered!,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
