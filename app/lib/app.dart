import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:parchi/core/router/app_router.dart';
import 'package:parchi/core/router/root_messenger.dart';
import 'package:parchi/core/security/app_lock_gate.dart';
import 'package:parchi/core/sync/sync_scheduler.dart';
import 'package:parchi/core/theme/app_theme.dart';
import 'package:parchi/core/theme/theme_controller.dart';
import 'package:parchi/features/capture/application/draft_queue.dart';
import 'package:parchi/features/capture/application/share_intake.dart';
import 'package:parchi/features/reminders/reminders_setup.dart';
import 'package:parchi/features/settings/application/appearance.dart';
import 'package:parchi/features/settings/application/language.dart';
import 'package:parchi/features/today/application/home_widget.dart';

/// Root widget: theme, locale (EN/UR, RTL for Urdu) and router.
/// Typography follows the resolved locale via [localizeTheme].
class ParchiApp extends ConsumerWidget {
  const ParchiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(themeControllerProvider);
    // Shares (WhatsApp text, voice notes) start arriving from here.
    ref
      ..watch(shareIntakeProvider)
      // Reads queued shares while signed in (null otherwise).
      ..watch(draftQueueProvider)
      // Syncs while signed in (SYNC-03).
      ..watch(syncSchedulerProvider)
      // Notifications and daily summaries while signed in (REM).
      ..watch(remindersSetupProvider)
      // Adopts the synced business language on a fresh device (SET-02).
      ..watch(languageAdoptionProvider)
      ..watch(themeAdoptionProvider)
      // Home screen widget (V2-F).
      ..watch(homeWidgetSyncProvider);
    return MaterialApp.router(
      scaffoldMessengerKey: rootMessengerKey,
      onGenerateTitle: (context) => context.l10n.appTitle,
      locale: ref.watch(localeControllerProvider).locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: buildAppTheme(
        settings.tokens(Brightness.light),
        Brightness.light,
      ),
      darkTheme: buildAppTheme(
        settings.tokens(Brightness.dark),
        Brightness.dark,
      ),
      themeMode: settings.mode,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => Theme(
        data: localizeTheme(
          Theme.of(context),
          Localizations.localeOf(context).languageCode,
        ),
        child: AppLockGate(child: child!),
      ),
    );
  }
}
