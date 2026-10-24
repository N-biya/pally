import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/core/utils/phone.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/core/widgets/whatsapp_button.dart';
import 'package:parchi/features/customers/application/customer_detail.dart';
import 'package:parchi/features/customers/presentation/widgets/address_sheet.dart';
import 'package:parchi/features/customers/presentation/widgets/khata_panel.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';
import 'package:parchi/features/orders/presentation/widgets/order_actions.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/customers/:id` (CUS-04, FE §5.14).
class CustomerDetailScreen extends ConsumerWidget {
  const CustomerDetailScreen({required this.customerId, super.key});

  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final customer = ref.watch(customerProvider(customerId));
    return switch (customer) {
      AsyncData(value: final c?) => _Detail(customer: c),
      AsyncData() => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.customerNotFound)),
      ),
      AsyncError() => Scaffold(body: Center(child: Text(l10n.authErrUnknown))),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

class _Detail extends ConsumerWidget {
  const _Detail({required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final t = context.tokens;
    final c = customer;
    final launcher = ref.watch(contactLauncherProvider);
    final addresses =
        ref.watch(customerAddressesProvider(c.id)).value ?? const [];
    final orders = ref.watch(customerOrdersProvider(c.id)).value ?? const [];
    final khata = khataFrom(ref.watch(customerSummaryProvider(c.id)), orders);
    final last = lastOrderOf(orders);
    final place = addresses.where((a) => a.isDefault).firstOrNull?.area;

    return Scaffold(
      appBar: AppBar(
        title: Text(c.name),
        actions: [
          IconButton(
            tooltip: l10n.customerEdit,
            icon: const Icon(PhosphorIconsRegular.pencilSimple),
            onPressed: () => unawaited(context.push(Routes.editCustomer(c.id))),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          if (c.phone != null) ...[
            Ltr(
              child: Text(
                Phone.display(c.phone!),
                style: context.type.numM.copyWith(color: t.inkMuted),
              ),
            ),
            const SizedBox(height: AppSpace.s8),
            Wrap(
              spacing: AppSpace.s8,
              runSpacing: AppSpace.s8,
              children: [
                ParchiButton(
                  label: l10n.customerCall,
                  variant: ParchiButtonVariant.secondary,
                  icon: const Icon(PhosphorIconsRegular.phone),
                  onPressed: () => unawaited(launcher.call(c.phone!)),
                ),
                WhatsAppButton(
                  label: l10n.customerWhatsApp,
                  onPressed: () => unawaited(launcher.whatsApp(c.phone!)),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s16),
          ],
          KhataPanel(
            khata: khata,
            onRemind: c.phone == null
                ? null
                : () => unawaited(
                    launcher.whatsApp(
                      c.phone!,
                      text: khataReminder(l10n, name: c.name, khata: khata),
                    ),
                  ),
          ),
          const SizedBox(height: AppSpace.s16),
          ParchiButton(
            label: l10n.newOrderFor(c.name),
            variant: ParchiButtonVariant.stamp,
            expand: true,
            icon: const Icon(PhosphorIconsBold.plus),
            onPressed: () =>
                unawaited(context.push(Routes.newOrderFor(customerId: c.id))),
          ),
          if (last != null) ...[
            const SizedBox(height: AppSpace.s8),
            ParchiButton(
              label: l10n.orderSameAsLast,
              variant: ParchiButtonVariant.secondary,
              expand: true,
              icon: const Icon(PhosphorIconsRegular.arrowsClockwise),
              onPressed: () =>
                  unawaited(OrderActions.duplicate(context, ref, last.order)),
            ),
          ],
          const SizedBox(height: AppSpace.s16),
          SectionHeader(
            l10n.customerAddresses,
            trailing: ParchiButton(
              label: l10n.addAddress,
              variant: ParchiButtonVariant.text,
              onPressed: () =>
                  unawaited(AddressSheet.show(context, customerId: c.id)),
            ),
          ),
          for (final a in addresses) _AddressTile(address: a),
          if ((c.notes ?? '').isNotEmpty) ...[
            SectionHeader(l10n.customerNotes),
            Text(c.notes!, style: context.type.bodyL),
          ],
          SectionHeader(l10n.customerOrderHistory),
          if (orders.isEmpty) Text(l10n.customerNoOrders),
          for (final v in orders)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                bottom: AppSpace.betweenSlips,
              ),
              child: ParchiSlip(
                data: slipFromOrder(v, customerName: c.name, place: place),
                onTap: () => unawaited(context.push(Routes.order(v.order.id))),
              ),
            ),
        ],
      ),
    );
  }
}

class _AddressTile extends ConsumerWidget {
  const _AddressTile({required this.address});

  final CustomerAddress address;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final a = address;
    return ListTile(
      contentPadding: EdgeInsetsDirectional.zero,
      leading: Icon(
        a.isDefault ? PhosphorIconsFill.mapPin : PhosphorIconsRegular.mapPin,
      ),
      title: Text(a.label ?? a.addressText),
      subtitle: Text(
        [
          if (a.label != null) a.addressText,
          ?a.area,
          if (a.isDefault) l10n.addressDefault,
        ].join('\n'),
      ),
      trailing: a.mapsUrl == null
          ? null
          : IconButton(
              tooltip: l10n.openInMaps,
              icon: const Icon(PhosphorIconsRegular.mapTrifold),
              onPressed: () => unawaited(
                ref.read(contactLauncherProvider).openUrl(a.mapsUrl!),
              ),
            ),
      onTap: () => unawaited(
        AddressSheet.show(context, customerId: a.customerId, existing: a),
      ),
    );
  }
}
