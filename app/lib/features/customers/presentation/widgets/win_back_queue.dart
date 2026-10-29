import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/messaging.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/phone.dart';
import 'package:parchi/core/widgets/directional_icon.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/features/customers/data/customer_summaries.dart';
import 'package:parchi/features/messages/application/message_sender.dart';
import 'package:parchi/features/messages/domain/template_engine.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Click-to-chat queue (GROW-03): one customer at a time, "Open WhatsApp"
/// (logged in the message log) then "Next".
class WinBackQueue extends ConsumerStatefulWidget {
  const WinBackQueue({
    required this.customers,
    required this.template,
    super.key,
  });

  final List<CustomerSummary> customers;
  final MessageTemplate template;

  @override
  ConsumerState<WinBackQueue> createState() => _WinBackQueueState();
}

class _WinBackQueueState extends ConsumerState<WinBackQueue> {
  int _index = 0;
  int _sentCount = 0;
  bool _sent = false;

  String _text(CustomerSummary c) => renderTemplate(
    widget.template.body,
    customerFacts(
      customerName: c.customer.name,
      businessName: ref.watch(currentBusinessProvider).value?.name,
    ),
    language: widget.template.language,
  );

  Future<void> _send(CustomerSummary c) async {
    await ref
        .read(messageSenderProvider)
        .send(
          phone: c.customer.phone,
          text: _text(c),
          customerId: c.customer.id,
          kind: widget.template.kind,
        );
    if (!mounted) return;
    setState(() {
      if (!_sent) _sentCount++;
      _sent = true;
    });
  }

  void _next() => setState(() {
    _index++;
    _sent = false;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    final type = context.type;
    final total = widget.customers.length;
    if (_index >= total) {
      return Center(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          child: Text(
            l10n.winBackDone(_sentCount),
            style: type.titleM,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final c = widget.customers[_index];
    final phone = c.customer.phone;
    return ListView(
      padding: const EdgeInsetsDirectional.all(AppSpace.screen),
      children: [
        Text(
          l10n.winBackProgress(_index + 1, total),
          style: type.label.copyWith(color: t.inkMuted),
        ),
        const SizedBox(height: AppSpace.s8),
        Card(
          child: Padding(
            padding: const EdgeInsetsDirectional.all(AppSpace.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(c.customer.name, style: type.titleM),
                if (phone != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Ltr(
                      child: Text(Phone.display(phone), style: type.numS),
                    ),
                  ),
                const SizedBox(height: AppSpace.s12),
                Text(_text(c), style: type.bodyM),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.s16),
        ParchiButton(
          label: _sent ? l10n.winBackSent : l10n.winBackSend,
          icon: Icon(
            _sent
                ? PhosphorIconsRegular.check
                : PhosphorIconsRegular.whatsappLogo,
          ),
          onPressed: () => unawaited(_send(c)),
        ),
        const SizedBox(height: AppSpace.s8),
        ParchiButton(
          label: l10n.winBackNext,
          variant: ParchiButtonVariant.secondary,
          icon: const DirectionalIcon(PhosphorIconsRegular.arrowRight),
          onPressed: _next,
        ),
      ],
    );
  }
}
