import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/customers/application/customer_detail.dart';
import 'package:parchi/features/orders/application/order_form.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Delivery or pickup, date, time window and address (ORD-02).
class OrderDeliverySection extends ConsumerStatefulWidget {
  const OrderDeliverySection({
    required this.form,
    required this.presets,
    super.key,
    this.dateError,
    this.wrap,
  });

  /// Decorates `type`, `date`, `time` and `address` (AI review).
  final Widget Function(String field, Widget child)? wrap;

  final OrderForm form;
  final List<TimeWindow> presets;
  final String? dateError;

  @override
  ConsumerState<OrderDeliverySection> createState() => _State();
}

class _State extends ConsumerState<OrderDeliverySection> {
  late final _address = TextEditingController(text: widget.form.address);
  String? _filledFor;

  OrderForm get f => widget.form;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  void _setAddress(String text) {
    _address.text = text;
    f
      ..address = text
      ..touch();
  }

  Future<void> _pickDate() async {
    final today = karachiDay(DateTime.now());
    final initial = f.date ?? today;
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 2),
    );
    if (picked != null) {
      f.setDate(DateTime.utc(picked.year, picked.month, picked.day));
    }
  }

  Future<void> _customWindow() async {
    int? toMinutes(TimeOfDay? t) => t == null ? null : t.hour * 60 + t.minute;
    final start = toMinutes(
      await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 16, minute: 0),
      ),
    );
    if (start == null || !mounted) return;
    final end = toMinutes(
      await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: (start ~/ 60 + 2) % 24, minute: 0),
      ),
    );
    f.setWindow(start, end != null && end > start ? end : null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = l10n.localeName;
    final customer = f.customer;
    final loaded = customer == null
        ? null
        : ref.watch(customerAddressesProvider(customer.id)).value;
    final saved = loaded ?? const <CustomerAddress>[];
    // Newly picked customer: prefill their default address once.
    if (customer != null && loaded != null && _filledFor != customer.id) {
      _filledFor = customer.id;
      final def = loaded.where((a) => a.isDefault).firstOrNull;
      if (!f.isEdit && def != null && _address.text.trim().isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _setAddress(def.addressText),
        );
      }
    }
    final isPreset = widget.presets.any(
      (w) => w.start == f.windowStart && w.end == f.windowEnd,
    );
    final delivery = f.deliveryType == DeliveryType.delivery;
    const gap = SizedBox(height: AppSpace.s16);
    Widget wrap(String field, Widget child) =>
        widget.wrap == null ? child : widget.wrap!(field, child);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.orderDelivery),
        wrap(
          'type',
          SegmentedButton<DeliveryType>(
            segments: [
              ButtonSegment(
                value: DeliveryType.delivery,
                label: Text(l10n.orderTypeDelivery),
                icon: const Icon(PhosphorIconsRegular.moped),
              ),
              ButtonSegment(
                value: DeliveryType.pickup,
                label: Text(l10n.orderTypePickup),
                icon: const Icon(PhosphorIconsRegular.storefront),
              ),
            ],
            selected: {f.deliveryType},
            onSelectionChanged: (s) => f.setDeliveryType(s.first),
          ),
        ),
        gap,
        Text(l10n.orderDate, style: context.type.label),
        const SizedBox(height: AppSpace.s8),
        wrap(
          'date',
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              icon: const Icon(PhosphorIconsRegular.calendarBlank),
              label: Text(
                f.date == null
                    ? l10n.pickDate
                    : relativeDayLabel(f.date!, l10n),
              ),
              onPressed: () => unawaited(_pickDate()),
            ),
          ),
        ),
        if (widget.dateError != null)
          Text(
            widget.dateError!,
            style: context.type.caption.copyWith(color: context.tokens.danger),
          ),
        gap,
        Text(l10n.orderTime, style: context.type.label),
        const SizedBox(height: AppSpace.s8),
        wrap(
          'time',
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: [
              ChoiceChip(
                label: Text(l10n.orderTimeAny),
                selected: f.windowStart == null,
                onSelected: (_) => f.setWindow(null, null),
              ),
              for (final w in widget.presets)
                ChoiceChip(
                  label: Text(formatWindowMinutes(w.start, w.end, locale)),
                  selected: f.windowStart == w.start && f.windowEnd == w.end,
                  onSelected: (_) => f.setWindow(w.start, w.end),
                ),
              ChoiceChip(
                label: Text(
                  f.windowStart != null && !isPreset
                      ? formatWindowMinutes(f.windowStart!, f.windowEnd, locale)
                      : l10n.orderTimeCustom,
                ),
                selected: f.windowStart != null && !isPreset,
                onSelected: (_) => unawaited(_customWindow()),
              ),
            ],
          ),
        ),
        if (delivery) ...[
          gap,
          if (saved.isNotEmpty) ...[
            Wrap(
              spacing: AppSpace.s8,
              runSpacing: AppSpace.s8,
              children: [
                for (final a in saved)
                  ActionChip(
                    avatar: const Icon(PhosphorIconsRegular.mapPin, size: 18),
                    label: Text(a.label ?? a.addressText),
                    onPressed: () => _setAddress(a.addressText),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.s8),
          ],
          wrap(
            'address',
            ParchiInput(
              label: l10n.orderAddress,
              hint: l10n.orderAddressHint,
              controller: _address,
              maxLines: 2,
              onChanged: (v) => f
                ..address = v
                ..touch(),
            ),
          ),
        ],
      ],
    );
  }
}
