import 'dart:async';

import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/models/order_enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/ai_field.dart';
import 'package:parchi/core/widgets/capture_sheet.dart';
import 'package:parchi/core/widgets/day_strip.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';
import 'package:parchi/core/widgets/payment_tag.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:parchi/dev/gallery_samples.dart';
import 'package:parchi/dev/gallery_sections.dart';

/// Order-related samples: stamps, tags, money, slips, AI fields, days.
List<Widget> orderSections({required bool urdu}) => [
  const GallerySection('Status stamps (tap to press)', [_Stamps()]),
  GallerySection('Payment tags + money', [
    Wrap(
      spacing: AppSpace.s8,
      runSpacing: AppSpace.s8,
      children: [for (final p in PaymentStatus.values) PaymentTag(p)],
    ),
    const Wrap(
      spacing: AppSpace.s16,
      children: [
        MoneyText(480000),
        MoneyText(280000, tone: MoneyTone.due),
        MoneyText(200050, tone: MoneyTone.paid),
      ],
    ),
  ]),
  GallerySection('Slips', [
    ParchiSlip(
      data: GallerySamples.slip(urdu: urdu),
      onTap: () {},
    ),
    ParchiSlip(
      data: GallerySamples.slip(
        urdu: urdu,
        status: OrderStatus.ready,
        overdue: true,
      ),
    ),
    ParchiSlip(
      data: GallerySamples.slip(
        urdu: urdu,
        status: OrderStatus.delivered,
        fulfilment: Fulfilment.pickup,
        duePaisa: 0,
        payment: PaymentStatus.paid,
      ),
      variant: SlipVariant.full,
    ),
    ParchiSlip(
      data: GallerySamples.slip(urdu: urdu),
      variant: SlipVariant.receipt,
      businessName: 'Sweet Tooth Bakes',
    ),
  ]),
  const GallerySection('AI fields', [_AiFields()]),
  GallerySection('Day strip + capture sheet', [
    const _Days(),
    Builder(
      builder: (context) => ParchiButton(
        label: 'Open capture sheet',
        variant: ParchiButtonVariant.secondary,
        onPressed: () => unawaited(
          CaptureSheet.show(
            context,
            onPaste: () {},
            onVoice: () {},
            onManual: () {},
          ),
        ),
      ),
    ),
  ]),
];

class _Stamps extends StatefulWidget {
  const _Stamps();

  @override
  State<_Stamps> createState() => _StampsState();
}

class _StampsState extends State<_Stamps> {
  OrderStatus _cycling = OrderStatus.newOrder;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpace.s12,
    runSpacing: AppSpace.s12,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final s in OrderStatus.values) StatusStamp(s),
      GestureDetector(
        onTap: () => setState(
          () => _cycling = OrderStatus
              .values[(_cycling.index + 1) % OrderStatus.values.length],
        ),
        child: StatusStamp(_cycling),
      ),
    ],
  );
}

class _AiFields extends StatelessWidget {
  const _AiFields();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final c in AiConfidence.values) ...[
        AiField(
          confidence: c,
          sourceSnippet: 'Saturday ko chahiye, 4 baje tak',
          child: ParchiInput(label: 'Delivery date (${c.name})'),
        ),
        const SizedBox(height: AppSpace.s12),
      ],
    ],
  );
}

class _Days extends StatefulWidget {
  const _Days();

  @override
  State<_Days> createState() => _DaysState();
}

class _DaysState extends State<_Days> {
  late DateTime _selected = karachiDay(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final today = karachiDay(DateTime.now());
    return DayStrip(
      selected: _selected,
      onSelected: (d) => setState(() => _selected = d),
      orderCounts: {
        today: 3,
        today.add(const Duration(days: 1)): 1,
        today.add(const Duration(days: 3)): 6,
      },
    );
  }
}
