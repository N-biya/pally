import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/features/messages/domain/template_engine.dart';

/// The friendly name of a placeholder ("Customer name" for
/// `customer_name`).
String placeholderLabel(String name, AppLocalizations l10n) => switch (name) {
  'customer_name' => l10n.phCustomerName,
  'order_number' => l10n.phOrderNumber,
  'items' => l10n.phItems,
  'items_short' => l10n.phItemsShort,
  'delivery_date' => l10n.phDeliveryDate,
  'delivery_time' => l10n.phDeliveryTime,
  'total' => l10n.phTotal,
  'paid' => l10n.phPaid,
  'balance' => l10n.phBalance,
  'business_name' => l10n.phBusinessName,
  _ => l10n.phAddress,
};

/// Chips that insert `{placeholder}` into the template body.
class PlaceholderChips extends StatelessWidget {
  const PlaceholderChips({required this.onInsert, super.key});

  final ValueChanged<String> onInsert;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Wrap(
      spacing: AppSpace.s8,
      runSpacing: AppSpace.s8,
      children: [
        for (final p in templatePlaceholders)
          ActionChip(
            label: Text(placeholderLabel(p, l10n)),
            onPressed: () => onInsert(p),
          ),
      ],
    );
  }
}

/// The body rendered with a sample order, as the customer would see it.
class TemplatePreview extends StatelessWidget {
  const TemplatePreview({
    required this.body,
    required this.language,
    super.key,
  });

  final String body;
  final String language;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    final now = DateTime.now();
    final item = OrderItem(
      id: 'sample',
      businessId: 'sample',
      orderId: 'sample',
      itemName: l10n.tplSampleItem,
      quantity: 2,
      unitPricePaisa: 150000,
      lineTotalPaisa: 300000,
      createdAt: now,
      updatedAt: now,
    );
    final facts = (
      customerName: l10n.tplSampleCustomer,
      orderNumber: 1024,
      items: [item],
      deliveryDate: now.add(const Duration(days: 1)),
      windowStart: 16 * 60,
      windowEnd: 18 * 60,
      totalPaisa: 300000,
      paidPaisa: 100000,
      businessName: l10n.tplSampleBusiness,
      address: l10n.tplSampleAddress,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.paperSunken,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(AppSpace.s12),
        child: Text(
          renderTemplate(body, facts, language: language),
          style: context.type.bodyM,
        ),
      ),
    );
  }
}
