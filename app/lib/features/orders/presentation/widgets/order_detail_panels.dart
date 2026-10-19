import 'dart:async';

import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/core/utils/phone.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// A titled sunken panel (FE §5.6).
class DetailPanel extends StatelessWidget {
  const DetailPanel({
    required this.title,
    required this.child,
    super.key,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHeader(title, trailing: trailing),
      Container(
        padding: const EdgeInsetsDirectional.all(AppSpace.s16),
        decoration: BoxDecoration(
          color: context.tokens.paperSunken,
          borderRadius: BorderRadius.circular(AppRadius.slip),
        ),
        child: child,
      ),
    ],
  );
}

/// `qty × name (variant) … line total`, notes in italic with a pen.
class ItemsPanel extends StatelessWidget {
  const ItemsPanel({required this.entry, super.key});

  final OrderEntry entry;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DetailPanel(
      title: context.l10n.orderItems,
      child: Column(
        children: [
          for (final i in entry.view.items)
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                vertical: AppSpace.s4,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Ltr(
                        child: Text(
                          '${formatQuantity(i.quantity)} ×',
                          style: context.type.numS,
                        ),
                      ),
                      const SizedBox(width: AppSpace.s8),
                      Expanded(
                        child: Text(
                          i.variantName == null
                              ? i.itemName
                              : '${i.itemName} (${i.variantName})',
                          style: context.type.bodyL,
                        ),
                      ),
                      MoneyText(i.lineTotalPaisa),
                    ],
                  ),
                  if (i.customNote != null)
                    Row(
                      children: [
                        Icon(
                          PhosphorIconsRegular.pen,
                          size: 14,
                          color: t.inkMuted,
                        ),
                        const SizedBox(width: AppSpace.s4),
                        Expanded(
                          child: Text(
                            i.customNote!,
                            style: context.type.caption.copyWith(
                              fontStyle: FontStyle.italic,
                              color: t.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Type, date, window, address (→ Maps) and the customer's phone.
class DeliveryPanel extends StatelessWidget {
  const DeliveryPanel({required this.entry, required this.launcher, super.key});

  final OrderEntry entry;
  final ContactLauncher launcher;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final o = entry.order;
    final phone = entry.customer?.phone;
    final pickup = o.deliveryType == DeliveryType.pickup;
    final mapsQuery =
        o.mapsUrl ??
        (o.addressText == null
            ? null
            : Uri.https('www.google.com', '/maps/search/', {
                'api': '1',
                'query': o.addressText,
              }).toString());
    Widget row(IconData icon, String text, {VoidCallback? onTap}) => ListTile(
      dense: true,
      contentPadding: EdgeInsetsDirectional.zero,
      leading: Icon(icon),
      title: Text(text, style: context.type.bodyL),
      onTap: onTap,
    );
    return DetailPanel(
      title: l10n.orderDelivery,
      child: Column(
        children: [
          row(
            pickup
                ? PhosphorIconsRegular.storefront
                : PhosphorIconsRegular.moped,
            pickup ? l10n.orderTypePickup : l10n.orderTypeDelivery,
          ),
          row(
            PhosphorIconsRegular.calendarBlank,
            o.deliveryDate == null
                ? l10n.orderNoDate
                : formatDateLong(o.deliveryDate!, l10n.localeName),
          ),
          row(
            PhosphorIconsRegular.clock,
            o.windowStart == null
                ? l10n.orderAnyTime
                : formatWindowMinutes(
                    o.windowStart!,
                    o.windowEnd,
                    l10n.localeName,
                  ),
          ),
          if (!pickup)
            row(
              PhosphorIconsRegular.mapPin,
              o.addressText ?? l10n.orderNoAddress,
              onTap: mapsQuery == null
                  ? null
                  : () => unawaited(launcher.openUrl(mapsQuery)),
            ),
          if (phone != null)
            Row(
              children: [
                Expanded(
                  child: Ltr(
                    child: Text(Phone.display(phone), style: context.type.numM),
                  ),
                ),
                IconButton(
                  tooltip: l10n.customerCall,
                  icon: const Icon(PhosphorIconsRegular.phone),
                  onPressed: () => unawaited(launcher.call(phone)),
                ),
                IconButton(
                  tooltip: l10n.customerWhatsApp,
                  icon: const Icon(PhosphorIconsRegular.whatsappLogo),
                  onPressed: () => unawaited(launcher.whatsApp(phone)),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Collapsible raw WhatsApp text or transcript.
class OriginalMessagePanel extends StatelessWidget {
  const OriginalMessagePanel({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: context.tokens.paperSunken,
      borderRadius: BorderRadius.circular(AppRadius.slip),
    ),
    child: ExpansionTile(
      shape: const Border(),
      title: Text(context.l10n.orderOriginal, style: context.type.label),
      childrenPadding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.s16,
        0,
        AppSpace.s16,
        AppSpace.s16,
      ),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [SelectableText(text, style: context.type.bodyM)],
    ),
  );
}
