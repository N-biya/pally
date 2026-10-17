import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Thin bar under the app bar while offline (FE §3.7). Calm, not alarming:
/// everything keeps working locally.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      liveRegion: true,
      child: ColoredBox(
        color: t.paperSunken,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.screen,
            vertical: AppSpace.s8,
          ),
          child: Row(
            children: [
              Icon(
                PhosphorIconsRegular.cellSignalSlash,
                size: 20,
                color: t.inkMuted,
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  context.l10n.offlineBanner,
                  style: context.type.caption.copyWith(color: t.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
