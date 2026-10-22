import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/theme/effects_controller.dart';
import 'package:parchi/core/theme/presets.dart';
import 'package:parchi/core/theme/theme_controller.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:parchi/features/onboarding/presentation/look_screen.dart';
import 'package:parchi/features/settings/application/appearance.dart';
import 'package:parchi/features/settings/presentation/widgets/colour_picker_sheet.dart';

/// `/settings/appearance` (SET-03, FE §2.3, §5.18). Every change applies to
/// the whole app at once, so the preview at the top is always live.
class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    // Keeps the business loaded for saving the choice.
    ref.watch(currentBusinessProvider);
    final theme = ref.watch(themeControllerProvider);
    final brightness = Theme.of(context).brightness;
    final urdu = Localizations.localeOf(context).languageCode == 'ur';
    final custom = theme.custom;
    void choose(ThemeSettings next) => unawaited(chooseTheme(ref, next));

    Future<void> pick({required bool stamp}) async {
      final current = theme.tokens(Brightness.light);
      final picked = await showColourPicker(
        context,
        title: stamp
            ? l10n.appearanceHighlightColour
            : l10n.appearanceMainColour,
        initial: stamp
            ? (custom?.stamp ?? current.stamp)
            : (custom?.brand ?? current.brand),
      );
      if (picked == null) return;
      choose(
        theme.copyWith(
          custom: () => (
            brand: stamp ? (custom?.brand ?? current.brand) : picked,
            stamp: stamp ? picked : (custom?.stamp ?? current.stamp),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsAppearance)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.screen),
        children: [
          ParchiSlip(data: LookScreen.sampleSlip(urdu: urdu)),
          const SizedBox(height: AppSpace.s12),
          Row(
            children: [
              ParchiButton(label: l10n.save, onPressed: () {}),
              const SizedBox(width: AppSpace.s16),
              const StatusStamp(OrderStatus.delivered),
            ],
          ),
          const SizedBox(height: AppSpace.s24),
          SectionHeader(l10n.appearanceMode),
          SegmentedButton<ThemeMode>(
            segments: [
              ButtonSegment(
                value: ThemeMode.system,
                label: Text(l10n.modeSystem),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                label: Text(l10n.modeLight),
              ),
              ButtonSegment(value: ThemeMode.dark, label: Text(l10n.modeDark)),
            ],
            selected: {theme.mode},
            onSelectionChanged: (s) => choose(theme.copyWith(mode: s.single)),
          ),
          const SizedBox(height: AppSpace.s24),
          SectionHeader(l10n.onbColours),
          SizedBox(
            height: 88,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final preset in ThemePreset.values)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: AppSpace.s12,
                    ),
                    child: ThemeSwatch(
                      label: preset.label(l10n),
                      colors: preset.tokens(brightness),
                      selected: custom == null && preset == theme.preset,
                      onTap: () => choose(
                        theme.copyWith(preset: preset, custom: () => null),
                      ),
                    ),
                  ),
                ThemeSwatch(
                  label: l10n.appearanceCustom,
                  colors: theme.tokens(brightness),
                  selected: custom != null,
                  onTap: () => pick(stamp: false),
                ),
              ],
            ),
          ),
          if (custom != null) ...[
            const SizedBox(height: AppSpace.s16),
            _ColourRow(
              label: l10n.appearanceMainColour,
              color: custom.brand,
              onTap: () => pick(stamp: false),
            ),
            _ColourRow(
              label: l10n.appearanceHighlightColour,
              color: custom.stamp,
              onTap: () => pick(stamp: true),
            ),
            if (theme.customTheme?.adjusted ?? false)
              Text(
                l10n.appearanceAdjusted,
                style: context.type.caption.copyWith(
                  color: context.tokens.inkMuted,
                ),
              ),
          ],
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ParchiButton(
              label: l10n.appearanceReset,
              variant: ParchiButtonVariant.text,
              onPressed: theme == const ThemeSettings()
                  ? null
                  : () => choose(const ThemeSettings()),
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.appearanceReduceMotion),
            value: ref.watch(reduceEffectsProvider),
            onChanged: (v) => unawaited(
              ref.read(reduceEffectsProvider.notifier).set(reduce: v),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.appearancePaperTexture),
            value: ref.watch(paperTextureProvider),
            onChanged: (v) => unawaited(
              ref.read(paperTextureProvider.notifier).set(on: v),
            ),
          ),
        ],
      ),
    );
  }
}

class _ColourRow extends StatelessWidget {
  const _ColourRow({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    trailing: Container(
      width: AppSpace.s32,
      height: AppSpace.s32,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: context.tokens.rule),
      ),
    ),
    onTap: onTap,
  );
}
