import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/utils/share.dart';
import 'package:parchi/core/widgets/whatsapp_button.dart';
import 'package:parchi/features/delivery/application/delivery_list.dart';
import 'package:parchi/features/delivery/application/rider_list.dart';

/// "Send list to rider" (DLV-03): the share sheet with the formatted list,
/// so the seller picks the rider's WhatsApp chat.
class RiderShareBar extends ConsumerWidget {
  const RiderShareBar({required this.day, required this.sections, super.key});

  final DateTime day;
  final List<DeliverySection> sections;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        child: WhatsAppButton(
          label: l10n.dlvSendRider,
          onPressed: () => unawaited(
            ref.read(sharerProvider)(
              text: riderListText(day, sections, l10n),
              files: const [],
            ),
          ),
        ),
      ),
    );
  }
}
