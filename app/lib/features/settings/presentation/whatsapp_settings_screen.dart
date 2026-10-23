import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/settings/whatsapp_settings.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';

/// `/settings/whatsapp` (SET-04, PRD SET-3): which WhatsApp customer
/// messages open in. An app that isn't on this phone can't be picked.
class WhatsAppSettingsScreen extends ConsumerWidget {
  const WhatsAppSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final current = ref.watch(whatsAppAppProvider);
    // Until Android answers, both stay pickable.
    final installed = ref.watch(installedWhatsAppsProvider).value;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsWhatsapp)),
      body: RadioGroup<WhatsAppApp>(
        groupValue: current,
        onChanged: (a) {
          if (a == null) return;
          unawaited(ref.read(whatsAppAppProvider.notifier).set(a));
        },
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.all(AppSpace.screen),
              child: Text(
                l10n.whatsappIntro,
                style: context.type.bodyM.copyWith(
                  color: context.tokens.inkMuted,
                ),
              ),
            ),
            for (final (app, label) in [
              (WhatsAppApp.whatsapp, l10n.whatsappPersonal),
              (WhatsAppApp.business, l10n.whatsappBusiness),
            ])
              RadioListTile<WhatsAppApp>(
                value: app,
                title: Text(label),
                enabled: installed == null || installed.contains(app),
                subtitle: installed == null || installed.contains(app)
                    ? null
                    : Text(l10n.whatsappNotInstalled),
              ),
          ],
        ),
      ),
    );
  }
}
