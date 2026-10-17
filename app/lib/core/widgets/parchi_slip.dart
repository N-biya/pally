import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/order_enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/painters.dart';
import 'package:parchi/core/widgets/payment_tag.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

part 'parchi_slip_content.dart';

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
