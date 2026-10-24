import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/config/links.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/settings/ai_settings.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/settings/privacy` (SET-04, PRD SET-10, SEC §6): the same honest
/// explanation as onboarding, and the "Use AI to read orders" toggle.
class PrivacySettingsScreen extends ConsumerWidget {
  const PrivacySettingsScreen({super.key, this.policyUrl = privacyPolicyUrl});

  /// The privacy policy page; hidden when empty (not hosted yet).
  final String policyUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final enabled = ref.watch(aiReadingEnabledProvider);
    Widget point(IconData icon, String text) => Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: context.tokens.brand),
          const SizedBox(width: AppSpace.s12),
          Expanded(child: Text(text, style: context.type.bodyL)),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsPrivacy)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          Text(l10n.privacyIntro, style: context.type.titleM),
          const SizedBox(height: AppSpace.s16),
          point(PhosphorIconsRegular.paperPlaneTilt, l10n.onbAiBody1),
          point(PhosphorIconsRegular.eyeSlash, l10n.onbAiBody2),
          point(PhosphorIconsRegular.warningCircle, l10n.onbAiBody3),
          point(PhosphorIconsRegular.checkCircle, l10n.onbAiBody4),
          SwitchListTile(
            contentPadding: EdgeInsetsDirectional.zero,
            title: Text(l10n.onbAiToggle, style: context.type.label),
            subtitle: enabled ? null : Text(l10n.privacyOffNote),
            value: enabled,
            onChanged: (v) => unawaited(
              ref.read(aiReadingEnabledProvider.notifier).set(enabled: v),
            ),
          ),
          if (policyUrl.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ParchiButton(
                label: l10n.privacyPolicyLink,
                variant: ParchiButtonVariant.text,
                icon: const Icon(PhosphorIconsRegular.arrowSquareOut),
                onPressed: () => unawaited(
                  ref.read(contactLauncherProvider).openUrl(policyUrl),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
