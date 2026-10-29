import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/theme/presets.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/catalog/application/menu_card.dart';
import 'package:parchi/features/onboarding/presentation/look_screen.dart';

/// Menu card styling: colours (the app's own or any preset), an optional
/// headline stamp, and stickers to add.
class MenuCardControls extends StatelessWidget {
  const MenuCardControls({
    required this.preset,
    required this.onPreset,
    required this.headline,
    required this.onAddSticker,
    super.key,
  });

  /// Null = the seller's own app colours.
  final ThemePreset? preset;
  final ValueChanged<ThemePreset?> onPreset;
  final TextEditingController headline;
  final ValueChanged<String> onAddSticker;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.menuCardColours),
        SizedBox(
          height: 88,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpace.screen,
            ),
            children: [
              for (final p in [null, ...ThemePreset.values])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: AppSpace.s8),
                  child: ThemeSwatch(
                    label: p?.label(l10n) ?? l10n.menuCardYours,
                    colors: p?.tokens(Brightness.light) ?? t,
                    selected: p == preset,
                    onTap: () => onPreset(p),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          child: ParchiInput(
            label: l10n.menuCardHeadline,
            hint: l10n.menuCardHeadlineHint,
            controller: headline,
            textInputAction: TextInputAction.done,
          ),
        ),
        SectionHeader(l10n.menuCardStickers),
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.screen,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.menuCardStickersHint,
                style: context.type.caption.copyWith(color: t.inkMuted),
              ),
              const SizedBox(height: AppSpace.s8),
              Wrap(
                spacing: AppSpace.s4,
                runSpacing: AppSpace.s4,
                children: [
                  for (final e in menuStickerChoices)
                    IconButton(
                      onPressed: () => onAddSticker(e),
                      icon: Text(e, style: const TextStyle(fontSize: 26)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
