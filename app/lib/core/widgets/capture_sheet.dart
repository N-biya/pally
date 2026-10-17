import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/directional_icon.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Opened by the New button (FE §3.6): paste a message, pick a voice note,
/// or write the order by hand, plus the share-from-WhatsApp tip.
///
/// Each callback runs after the sheet closes. Clipboard auto-paste and the
/// audio picker belong to their screens (CAP tickets).
class CaptureSheet extends StatelessWidget {
  const CaptureSheet({
    required this.onPaste,
    required this.onVoice,
    required this.onManual,
    super.key,
    this.illustrations = const {},
  });

  final VoidCallback onPaste;
  final VoidCallback onVoice;
  final VoidCallback onManual;

  /// Optional line illustrations per option (DS-09); falls back to icons.
  final Map<CaptureOption, Widget> illustrations;

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onPaste,
    required VoidCallback onVoice,
    required VoidCallback onManual,
    Map<CaptureOption, Widget> illustrations = const {},
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => CaptureSheet(
      onPaste: onPaste,
      onVoice: onVoice,
      onManual: onManual,
      illustrations: illustrations,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;

    void pick(VoidCallback action) {
      Navigator.of(context).pop();
      action();
    }

    Widget option(
      CaptureOption o,
      PhosphorIconData icon,
      String title,
      String hint,
      VoidCallback action,
    ) => _OptionRow(
      art:
          illustrations[o] ??
          PhosphorIcon(
            icon,
            size: 40,
            color: t.brand,
            duotoneSecondaryColor: t.stamp,
          ),
      title: title,
      hint: hint,
      onTap: () => pick(action),
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpace.s16,
          AppSpace.s24,
          AppSpace.s16,
          AppSpace.s16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            option(
              CaptureOption.paste,
              PhosphorIconsDuotone.clipboardText,
              l10n.capturePaste,
              l10n.capturePasteHint,
              onPaste,
            ),
            option(
              CaptureOption.voice,
              PhosphorIconsDuotone.microphone,
              l10n.captureVoice,
              l10n.captureVoiceHint,
              onVoice,
            ),
            option(
              CaptureOption.manual,
              PhosphorIconsDuotone.pencilSimpleLine,
              l10n.captureManual,
              l10n.captureManualHint,
              onManual,
            ),
            const SizedBox(height: AppSpace.s16),
            _ShareTip(art: illustrations[CaptureOption.shareTip]),
          ],
        ),
      ),
    );
  }
}

enum CaptureOption { paste, voice, manual, shareTip }

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.art,
    required this.title,
    required this.hint,
    required this.onTap,
  });

  final Widget art;
  final String title;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.slip),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.s8,
          vertical: AppSpace.s12,
        ),
        child: Row(
          children: [
            ExcludeSemantics(child: SizedBox.square(dimension: 56, child: art)),
            const SizedBox(width: AppSpace.s16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: type.bodyL.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(hint, style: type.bodyM),
                ],
              ),
            ),
            DirectionalIcon(
              PhosphorIconsRegular.caretRight,
              size: 20,
              color: t.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _ShareTip extends StatelessWidget {
  const _ShareTip({this.art});

  final Widget? art;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.paperSunken,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(AppSpace.s12),
        child: Row(
          children: [
            ExcludeSemantics(
              child:
                  art ??
                  Icon(
                    PhosphorIconsRegular.shareNetwork,
                    color: t.inkMuted,
                  ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Text(
                context.l10n.captureTip,
                style: context.type.bodyM.copyWith(color: t.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
