import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/settings/ai_settings.dart';
import 'package:parchi/core/settings/whatsapp_settings.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/directional_icon.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/settings` (SET-01, FE §5.18): grouped rows, each with its current
/// value in `inkMuted` and a chevron that mirrors in RTL.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final business = ref.watch(currentBusinessProvider).value;
    final language = ref.watch(localeControllerProvider);
    final languageName = switch (language) {
      AppLanguage.system => l10n.languageSystem,
      AppLanguage.english => l10n.languageEnglish,
      AppLanguage.urdu => l10n.languageUrdu,
    };
    final whatsAppName = switch (ref.watch(whatsAppAppProvider)) {
      WhatsAppApp.whatsapp => l10n.whatsappPersonal,
      WhatsAppApp.business => l10n.whatsappBusiness,
    };
    final aiOn = ref.watch(aiReadingEnabledProvider);

    Widget section(String title, List<Widget> rows) => Padding(
      padding: const EdgeInsets.only(top: AppSpace.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
            child: SectionHeader(title),
          ),
          ...rows,
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.moreSettings)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.s32),
        children: [
          section(l10n.settingsBusiness, [
            _SettingsRow(
              l10n.settingsProfile,
              Routes.settingsBusiness,
              value: business?.name,
            ),
          ]),
          section(l10n.settingsAppearance, [
            _SettingsRow(l10n.settingsAppearance, Routes.settingsAppearance),
            _SettingsRow(
              l10n.settingsLanguage,
              Routes.settingsLanguage,
              value: languageName,
            ),
          ]),
          section(l10n.settingsWhatsapp, [
            _SettingsRow(
              l10n.settingsWhatsapp,
              Routes.settingsWhatsapp,
              value: whatsAppName,
            ),
            _SettingsRow(l10n.settingsReminders, Routes.settingsReminders),
          ]),
          section(l10n.settingsPrivacy, [
            _SettingsRow(
              l10n.settingsPrivacy,
              Routes.settingsPrivacy,
              value: aiOn ? l10n.privacyAiOn : l10n.privacyAiOff,
            ),
            _SettingsRow(l10n.settingsSecurity, Routes.settingsSecurity),
          ]),
          section(l10n.settingsData, [
            _SettingsRow(l10n.syncTitle, Routes.settingsSync),
            _SettingsRow(l10n.settingsExport, Routes.settingsExport),
            _SettingsRow(l10n.settingsAccount, Routes.settingsAccount),
          ]),
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow(this.title, this.path, {this.value});

  final String title;
  final String path;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final muted = context.tokens.inkMuted;
    return ListTile(
      title: Text(title),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value case final v?)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                v,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodyM.copyWith(color: muted),
              ),
            ),
          const SizedBox(width: AppSpace.s4),
          DirectionalIcon(PhosphorIconsRegular.caretRight, color: muted),
        ],
      ),
      onTap: () => context.push(path),
    );
  }
}
