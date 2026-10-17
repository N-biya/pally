import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/order_enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/payment_tag.dart';
import 'package:parchi/core/widgets/slip_painters.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// One line on a slip. `quantity` is pre-formatted ("12", "0.5 kg").
typedef SlipItem = ({String quantity, String name});

/// What a slip shows. Presentation-only; built from the order model.
@immutable
class SlipData {
  const SlipData({
    required this.orderNumber,
    required this.customerName,
    required this.status,
    required this.items,
    required this.fulfilment,
    required this.totalPaisa,
    required this.duePaisa,
    required this.payment,
    this.dueStart,
    this.dueEnd,
    this.place,
    this.overdue = false,
  });

  final int orderNumber;
  final String customerName;
  final OrderStatus status;
  final List<SlipItem> items;
  final Fulfilment fulfilment;
  final int totalPaisa;
  final int duePaisa;
  final PaymentStatus payment;
  final DateTime? dueStart;
  final DateTime? dueEnd;

  /// Short delivery area ("DHA Phase 5"); null for pickup.
  final String? place;

  /// Past its window and not delivered: shows the danger edge strip.
  final bool overdue;
}

enum SlipVariant {
  /// Lists: at most two item lines.
  compact,

  /// Order detail header: every item, plus the payment tag.
  full,

  /// Shareable image: business name, perforation top and bottom, thanks.
  receipt,
}

/// The order as a paper slip, the app's signature element (FE §3.1).
/// Swipe-to-advance lives in the orders feature (ORD tickets).
class ParchiSlip extends StatelessWidget {
  const ParchiSlip({
    required this.data,
    super.key,
    this.variant = SlipVariant.compact,
    this.businessName,
    this.onTap,
    this.onLongPress,
  });

  final SlipData data;
  final SlipVariant variant;

  /// Shown at the top of [SlipVariant.receipt].
  final String? businessName;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  static const int compactItemLines = 2;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final receipt = variant == SlipVariant.receipt;
    final perforation = PaintedStrip(painter: PerforationPainter(t.rule));

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        perforation,
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpace.s16,
            AppSpace.s4,
            AppSpace.s16,
            AppSpace.s12,
          ),
          child: _SlipContent(
            data: data,
            variant: variant,
            businessName: businessName,
          ),
        ),
        if (receipt) perforation,
      ],
    );

    return Semantics(
      container: true,
      button: onTap != null,
      label: slipSemanticsLabel(data, context.l10n),
      excludeSemantics: true,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Material(
        color: t.paperRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.slip),
          side: BorderSide(color: t.rule, width: t.ruleWidth),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Stack(
            children: [
              body,
              if (data.overdue)
                PositionedDirectional(
                  start: 0,
                  top: 0,
                  bottom: 0,
                  width: 4,
                  child: ColoredBox(color: t.danger),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Order 1024, Ayesha Khan, Saturday 17 October 4 pm to 6 pm, confirmed,
/// total 4,800 rupees, 2,800 due" (FE §3.1).
String slipSemanticsLabel(SlipData d, AppLocalizations l10n) {
  final locale = l10n.localeName;
  final start = d.dueStart;
  final when = start == null
      ? null
      : [
          formatDateLong(start, locale),
          if (d.dueEnd == null)
            formatTime(start, locale)
          else
            l10n.timeRange(
              formatTime(start, locale),
              formatTime(d.dueEnd!, locale),
            ),
        ].join(' ');
  return [
    l10n.slipOrder('${d.orderNumber}'),
    d.customerName,
    ?when,
    d.status.label(l10n),
    l10n.totalSpoken(l10n.rupeesSpoken(formatAmount(d.totalPaisa))),
    if (d.duePaisa > 0) l10n.dueSpoken(formatAmount(d.duePaisa)),
    if (d.overdue) l10n.overdue,
  ].join(', ');
}

class _SlipContent extends StatelessWidget {
  const _SlipContent({
    required this.data,
    required this.variant,
    required this.businessName,
  });

  final SlipData data;
  final SlipVariant variant;
  final String? businessName;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final l10n = context.l10n;
    final locale = l10n.localeName;
    final muted = type.numS.copyWith(color: t.inkMuted);
    // Mono has no Urdu glyphs: Urdu dates (month/day names) use body text.
    final dateStyle = type.uppercaseStamps
        ? muted
        : type.caption.copyWith(color: t.inkMuted);
    final compact = variant == SlipVariant.compact;
    final shown = compact
        ? data.items.take(ParchiSlip.compactItemLines).toList()
        : data.items;
    final hidden = data.items.length - shown.length;
    final start = data.dueStart;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (variant == SlipVariant.receipt && businessName != null) ...[
          Text(businessName!, style: type.titleM, textAlign: TextAlign.center),
          const SizedBox(height: AppSpace.s8),
        ],
        Row(
          children: [
            Ltr(child: Text('#${data.orderNumber}', style: muted)),
            const Spacer(),
            if (start != null)
              Flexible(
                child: Text(
                  '${formatDate(start, locale)} · '
                  '${ltrIsolate(formatTimeWindow(start, data.dueEnd, locale))}',
                  style: dateStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.s4),
        Row(
          children: [
            Expanded(
              child: Text(
                data.customerName,
                style: type.titleM.copyWith(
                  fontSize: 18,
                  height: (type.titleM.height ?? 1.3) * 20 / 18,
                ),
                maxLines: compact ? 1 : null,
                overflow: compact ? TextOverflow.ellipsis : null,
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            StatusStamp(data.status),
          ],
        ),
        const SizedBox(height: AppSpace.s8),
        for (var i = 0; i < shown.length; i++)
          Row(
            children: [
              Expanded(
                child: Text(
                  '${ltrIsolate(shown[i].quantity)} × ${shown[i].name}',
                  style: type.bodyM.copyWith(color: t.ink),
                  maxLines: compact ? 1 : null,
                  overflow: compact ? TextOverflow.ellipsis : null,
                ),
              ),
              if (hidden > 0 && i == shown.length - 1)
                Text(
                  l10n.moreItems(hidden),
                  style: type.caption.copyWith(color: t.inkMuted),
                ),
            ],
          ),
        const SizedBox(height: AppSpace.s8),
        PaintedStrip(painter: DashedRulePainter(t.rule), height: 9),
        const SizedBox(height: AppSpace.s8),
        _Footer(data: data, showPayment: !compact),
        if (variant == SlipVariant.receipt) ...[
          const SizedBox(height: AppSpace.s12),
          Text(l10n.thankYou, style: type.titleM, textAlign: TextAlign.center),
        ],
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.data, required this.showPayment});

  final SlipData data;
  final bool showPayment;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final l10n = context.l10n;
    final pickup = data.fulfilment == Fulfilment.pickup;

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      spacing: AppSpace.s8,
      runSpacing: AppSpace.s4,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              pickup
                  ? PhosphorIconsRegular.storefront
                  : PhosphorIconsRegular.moped,
              size: 20,
              color: pickup ? t.info : t.inkMuted,
            ),
            const SizedBox(width: AppSpace.s4),
            Text(
              pickup ? l10n.pickup : (data.place ?? ''),
              style: type.bodyM,
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MoneyText(data.totalPaisa),
            if (data.duePaisa > 0) ...[
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpace.s8,
                ),
                child: Text('·', style: type.bodyM),
              ),
              Text(l10n.dueLabel, style: type.bodyM.copyWith(color: t.stamp)),
              const SizedBox(width: AppSpace.s4),
              MoneyText(data.duePaisa, tone: MoneyTone.due),
            ],
            if (showPayment) ...[
              const SizedBox(width: AppSpace.s8),
              PaymentTag(data.payment),
            ],
          ],
        ),
      ],
    );
  }
}
