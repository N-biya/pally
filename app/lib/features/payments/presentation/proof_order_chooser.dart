import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:go_router/go_router.dart';
import 'package:parchi/core/domain/pricing.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/directional_icon.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/payments/application/proof_suggestions.dart';
import 'package:parchi/features/payments/data/payment_text_reader.dart';
import 'package:parchi/features/payments/domain/ocr/payment_ocr.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// OCR of a shared screenshot, for matching it to an order.
final FutureProviderFamily<String, String> sharedProofTextProvider =
    FutureProvider.autoDispose.family((ref, path) async {
      try {
        return await ref.read(paymentTextReaderProvider)(path);
      } on Object {
        return '';
      }
    });

/// "Which order is this for?" (PAY-04, FE §5.11) for a payment screenshot
/// shared into Parchi without an order.
class ProofOrderChooser extends ConsumerWidget {
  const ProofOrderChooser({required this.image, super.key});

  final String image;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = ref.watch(sharedProofTextProvider(image));
    final orders = ref.watch(orderEntriesProvider);
    final body = switch ((text, orders)) {
      (AsyncData(value: final t), AsyncData(value: final all)) => _list(
        context,
        suggestOrdersForProof(
          all,
          ocrText: t,
          now: DateTime.now(),
          amountPaisa: parsePaymentText(t).amountPaisa?.value,
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.payWhichOrder)),
      body: body,
    );
  }

  Widget _list(BuildContext context, List<OrderEntry> suggestions) {
    final l10n = context.l10n;
    if (suggestions.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(
            illustration: const AppIllustration(Illustration.emptyOrders),
            headline: l10n.payWhichOrder,
            message: l10n.payNoUnpaid,
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsetsDirectional.all(AppSpace.screen),
      children: [
        Text(l10n.payWhichOrderHint, style: context.type.bodyM),
        const SizedBox(height: AppSpace.s8),
        for (final e in suggestions)
          ListTile(
            contentPadding: EdgeInsetsDirectional.zero,
            title: Text(
              e.customerName.isEmpty
                  ? '#${e.order.orderNumber}'
                  : e.customerName,
            ),
            subtitle: Text(
              [
                l10n.payOrderDue(
                  e.order.orderNumber,
                  formatMoney(
                    balance(
                      totalPaisa: e.order.totalPaisa,
                      paidPaisa: e.view.paidPaisa,
                    ),
                  ),
                ),
                if (e.order.deliveryDate case final d?)
                  relativeDayLabel(d, l10n),
              ].join(' · '),
            ),
            trailing: const DirectionalIcon(PhosphorIconsRegular.caretRight),
            onTap: () => context.pushReplacement(
              Routes.newPayment(orderId: e.order.id, draftImage: image),
            ),
          ),
      ],
    );
  }
}
