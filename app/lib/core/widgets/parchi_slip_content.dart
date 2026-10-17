part of 'parchi_slip.dart';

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
    final pickup = data.deliveryType == DeliveryType.pickup;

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
            Flexible(
              child: Text(
                pickup ? l10n.pickup : (data.place ?? ''),
                style: type.bodyM,
              ),
            ),
          ],
        ),
        // Wraps onto extra lines at large text scales (FE §7).
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.s8,
          runSpacing: AppSpace.s4,
          children: [
            MoneyText(data.totalPaisa),
            if (data.duePaisa > 0) ...[
              Text('·', style: type.bodyM),
              Text(l10n.dueLabel, style: type.bodyM.copyWith(color: t.stamp)),
              MoneyText(data.duePaisa, tone: MoneyTone.due),
            ],
            if (showPayment) PaymentTag(data.payment),
          ],
        ),
      ],
    );
  }
}
