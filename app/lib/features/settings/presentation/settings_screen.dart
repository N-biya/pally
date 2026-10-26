import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/settings/ai_settings.dart';
import 'package:parchi/core/settings/whatsapp_settings.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/features/settings/presentation/widgets/settings_group.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/settings` (SET-01, FE §5.18): rows grouped on paper panels, each with
/// its current value in `inkMuted` and a chevron that mirrors in RTL.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final businessName = ref.watch(currentBusinessProvider).value?.name;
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
    final hasName = businessName != null && businessName.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.moreSettings)),
      body: ListView(
        padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s32),
        children: [
          SettingsGroup(
            rows: [
              SettingsRow(
                icon: PhosphorIconsRegular.storefront,
                title: hasName ? businessName : l10n.settingsProfile,
                subtitle: hasName ? l10n.settingsProfile : null,
                path: Routes.settingsBusiness,
              ),
            ],
          ),
          SettingsGroup(
            title: l10n.settingsGroupLook,
            rows: [
              SettingsRow(
                icon: PhosphorIconsRegular.palette,
                title: l10n.settingsAppearance,
                path: Routes.settingsAppearance,
              ),
              SettingsRow(
                icon: PhosphorIconsRegular.translate,
                title: l10n.settingsLanguage,
                value: languageName,
                path: Routes.settingsLanguage,
              ),
            ],
          ),
          SettingsGroup(
            title: l10n.pageGroup,
            rows: [
              SettingsRow(
                icon: PhosphorIconsRegular.storefront,
                title: l10n.pageTitle,
                path: Routes.settingsOrderPage,
              ),
            ],
          ),
          SettingsGroup(
            title: l10n.settingsGroupMessages,
            rows: [
              SettingsRow(
                icon: PhosphorIconsRegular.whatsappLogo,
                title: l10n.settingsWhatsapp,
                value: whatsAppName,
                path: Routes.settingsWhatsapp,
              ),
              SettingsRow(
                icon: PhosphorIconsRegular.bellRinging,
                title: l10n.settingsReminders,
                path: Routes.settingsReminders,
              ),
            ],
          ),
          SettingsGroup(
            title: l10n.settingsGroupPrivacy,
            rows: [
              SettingsRow(
                icon: PhosphorIconsRegular.eyeSlash,
                title: l10n.settingsPrivacy,
                value: aiOn ? l10n.privacyAiOn : l10n.privacyAiOff,
                path: Routes.settingsPrivacy,
              ),
              SettingsRow(
                icon: PhosphorIconsRegular.lockKey,
                title: l10n.settingsSecurity,
                path: Routes.settingsSecurity,
              ),
            ],
          ),
          SettingsGroup(
            title: l10n.settingsGroupData,
            rows: [
              SettingsRow(
                icon: PhosphorIconsRegular.arrowsClockwise,
                title: l10n.syncTitle,
                path: Routes.settingsSync,
              ),
              SettingsRow(
                icon: PhosphorIconsRegular.fileCsv,
                title: l10n.settingsExport,
                path: Routes.settingsExport,
              ),
              SettingsRow(
                icon: PhosphorIconsRegular.compass,
                title: l10n.tourReplay,
                path: Routes.tutorial,
              ),
              SettingsRow(
                icon: PhosphorIconsRegular.userCircle,
                title: l10n.settingsAccount,
                path: Routes.settingsAccount,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
