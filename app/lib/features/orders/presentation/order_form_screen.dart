import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/features/messages/presentation/confirmation_snack_bar.dart';
import 'package:parchi/features/orders/application/order_form.dart';
import 'package:parchi/features/orders/application/order_form_seed.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/orders/presentation/widgets/order_editor.dart';
import 'package:parchi/features/reminders/reminders_setup.dart';

/// `/orders/new` and `/orders/:id/edit` (ORD-02, FE §5.10).
class OrderFormScreen extends ConsumerWidget {
  const OrderFormScreen({super.key, this.orderId, this.customerId});

  /// Set when editing.
  final String? orderId;

  /// Preselected customer for a new order.
  final String? customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (orderId: orderId, customerId: customerId);
    return switch (ref.watch(orderFormSeedProvider(key))) {
      AsyncData(:final value) when value.missing => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.l10n.orderNotFound)),
      ),
      AsyncData(:final value) => _Body(seed: value),
      AsyncError() => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.l10n.authErrUnknown)),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.seed});
  final OrderFormSeed seed;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  // Created once: rebuilds must not reset what the seller typed.
  late final OrderForm form = OrderForm(
    existing: widget.seed.order,
    items: widget.seed.items,
    customer: widget.seed.customer,
    defaultDeliveryChargePaisa:
        widget.seed.business?.defaultDeliveryChargePaisa ?? 0,
  );

  @override
  void dispose() {
    form.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return OrderEditor(
      form: form,
      presets: timeWindowPresets(widget.seed.business),
      title: form.isEdit ? l10n.orderFormEdit : l10n.orderFormNew,
      onSaved: (context, saved) {
        if (!form.isEdit) unawaited(askNotificationPermissionOnce(ref));
        ScaffoldMessenger.of(context).showSnackBar(
          form.isEdit
              ? SnackBar(content: Text(l10n.orderSaved(saved.orderNumber)))
              : confirmationSnackBar(
                  context,
                  ref,
                  saved,
                  hasPhone: (form.customer?.phone ?? form.newCustomerPhone)
                      .trim()
                      .isNotEmpty,
                ),
        );
        if (form.isEdit) {
          context.pop();
        } else {
          context.pushReplacement(Routes.order(saved.id));
        }
      },
    );
  }
}
