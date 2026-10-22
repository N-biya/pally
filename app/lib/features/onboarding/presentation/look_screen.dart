import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/theme/presets.dart';
import 'package:parchi/core/theme/theme_controller.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';
import 'package:parchi/features/onboarding/presentation/widgets/onboarding_scaffold.dart';

extension ThemePresetLabel on ThemePreset {
  String label(AppLocalizations l10n) => switch (this) {
    ThemePreset.peachCream => l10n.presetPeachCream,
    ThemePreset.blushPink => l10n.presetBlushPink,
    ThemePreset.mintGreen => l10n.presetMintGreen,
    ThemePreset.lavenderMist => l10n.presetLavenderMist,
    ThemePreset.skyBlue => l10n.presetSkyBlue,
    ThemePreset.butterYellow => l10n.presetButterYellow,
    ThemePreset.lilacDream => l10n.presetLilacDream,
    ThemePreset.coralSunset => l10n.presetCoralSunset,
  };
}

/// Onboarding step 3 (ONB-03, FE §5.3): language, light/dark, colour preset,
/// with a live mini parchi. Choices apply to the whole app immediately.
class LookScreen extends ConsumerWidget {
  const LookScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = ref.watch(themeControllerProvider);
    final language = ref.watch(localeControllerProvider);
    final urdu = Localizations.localeOf(context).languageCode == 'ur';

    Widget heading(String text) => Padding(
      padding: const EdgeInsetsDirectional.only(
        top: AppSpace.s24,
        bottom: AppSpace.s8,
      ),
      child: Text(text, style: context.type.label),
    );

    return OnboardingScaffold(
      step: 3,
      title: l10n.onbLookTitle,
      bottom: ParchiButton(
        label: l10n.onbNext,
        expand: true,
        onPressed: () => context.go(Routes.onboardingAiPrivacy),
      ),
      body: [
        ParchiSlip(data: sampleSlip(urdu: urdu)),
        heading(l10n.onbLanguage),
        SegmentedButton<AppLanguage>(
          segments: [
            ButtonSegment(
              value: AppLanguage.english,
              label: Text(l10n.languageEnglish),
            ),
            ButtonSegment(
              value: AppLanguage.urdu,
              label: Text(l10n.languageUrdu),
            ),
          ],
          selected: {
            if (language == AppLanguage.system)
              urdu ? AppLanguage.urdu : AppLanguage.english
            else
              language,
          },
          onSelectionChanged: (s) => unawaited(
            ref.read(localeControllerProvider.notifier).set(s.single),
          ),
        ),
        heading(l10n.onbTheme),
        SegmentedButton<ThemeMode>(
          segments: [
            ButtonSegment(
              value: ThemeMode.system,
              label: Text(l10n.modeSystem),
            ),
            ButtonSegment(value: ThemeMode.light, label: Text(l10n.modeLight)),
            ButtonSegment(value: ThemeMode.dark, label: Text(l10n.modeDark)),
          ],
          selected: {theme.mode},
          onSelectionChanged: (s) => unawaited(
            ref.read(themeControllerProvider.notifier).setMode(s.single),
          ),
        ),
        heading(l10n.onbColours),
        Wrap(
          spacing: AppSpace.s12,
          runSpacing: AppSpace.s12,
          children: [
            for (final preset in ThemePreset.values)
              ThemeSwatch(
                label: preset.label(l10n),
                colors: preset.tokens(Theme.of(context).brightness),
                selected: preset == theme.preset,
                onTap: () => unawaited(
                  ref.read(themeControllerProvider.notifier).setPreset(preset),
                ),
              ),
          ],
        ),
      ],
    );
  }

  static SlipData sampleSlip({required bool urdu}) {
    final start = DateTime.now().toUtc().add(const Duration(days: 1));
    return SlipData(
      orderNumber: 1,
      customerName: urdu ? 'عائشہ خان' : 'Ayesha Khan',
      status: OrderStatus.confirmed,
      items: [
        (quantity: '1', name: urdu ? 'چاکلیٹ کیک' : 'Chocolate cake'),
        (quantity: '12', name: urdu ? 'کپ کیک' : 'Cupcakes'),
      ],
      deliveryType: DeliveryType.delivery,
      place: urdu ? 'گلبرگ' : 'Gulberg',
      totalPaisa: 480000,
      duePaisa: 280000,
      payment: PaymentStatus.partial,
      dueStart: start,
    );
  }
}

/// A preset (or custom) theme tile: its two colours on its own paper.
class ThemeSwatch extends StatelessWidget {
  const ThemeSwatch({
    required this.label,
    required this.colors,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final AppTokens colors;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.slip),
        child: Container(
          width: 96,
          padding: const EdgeInsetsDirectional.all(AppSpace.s8),
          decoration: BoxDecoration(
            color: colors.paperRaised,
            borderRadius: BorderRadius.circular(AppRadius.slip),
            border: Border.all(
              color: selected ? t.ink : t.rule,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _Dot(colors.brandSoft),
                  const SizedBox(width: AppSpace.s4),
                  _Dot(colors.stamp),
                ],
              ),
              const SizedBox(height: AppSpace.s4),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: context.type.caption.copyWith(color: colors.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
