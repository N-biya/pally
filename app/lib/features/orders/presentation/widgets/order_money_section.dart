import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/utils/money_input.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/orders/application/order_form.dart';

/// Delivery charge, discount and notes (ORD-02). Blank money = 0.
class OrderMoneySection extends StatefulWidget {
  const OrderMoneySection({required this.form, super.key});

  final OrderForm form;

  @override
  State<OrderMoneySection> createState() => _State();
}

class _State extends State<OrderMoneySection> {
  late final _charge = TextEditingController(
    text: _text(widget.form.deliveryChargePaisa),
  );
  late final _discount = TextEditingController(
    text: _text(widget.form.discountPaisa),
  );
  late final _notes = TextEditingController(text: widget.form.notes);

  static String _text(int paisa) => paisa == 0 ? '' : moneyInputText(paisa);

  OrderForm get f => widget.form;

  @override
  void dispose() {
    _charge.dispose();
    _discount.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Parses [v]; returns whether it's invalid.
  bool _money(String v, void Function(int) set) {
    final paisa = v.trim().isEmpty ? 0 : parseMoneyInput(v);
    if (paisa != null) set(paisa);
    return paisa == null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: AppSpace.s16);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.orderMoney),
        if (f.deliveryType == DeliveryType.delivery) ...[
          ParchiInput(
            label: l10n.orderDeliveryCharge,
            controller: _charge,
            prefixText: 'Rs',
            forceLtr: true,
            error: f.chargeInvalid ? l10n.moneyInvalid : null,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (v) => f
              ..chargeInvalid = _money(v, (p) => f.deliveryChargePaisa = p)
              ..touch(),
          ),
          gap,
        ],
        ParchiInput(
          label: l10n.orderDiscount,
          controller: _discount,
          prefixText: 'Rs',
          forceLtr: true,
          error: f.discountInvalid ? l10n.moneyInvalid : null,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (v) => f
            ..discountInvalid = _money(v, (p) => f.discountPaisa = p)
            ..touch(),
        ),
        gap,
        ParchiInput(
          label: l10n.orderNotes,
          hint: l10n.orderNotesHint,
          controller: _notes,
          maxLines: 3,
          onChanged: (v) => f
            ..notes = v
            ..touch(),
        ),
      ],
    );
  }
}
