import 'package:flutter/material.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Empty screen or list (FE §3.7): illustration, Fraunces headline, one
/// sentence, one action. Start-aligned, not a giant centred hero (FE §1).
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.headline,
    required this.message,
    super.key,
    this.illustration,
    this.icon,
    this.action,
  });

  final String headline;
  final String message;

  /// Line illustration (DS-09). Falls back to a duotone [icon].
  final Widget? illustration;
  final PhosphorIconData? icon;

  /// A single `ParchiButton`.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final art =
        illustration ??
        (icon == null
            ? null
            : PhosphorIcon(
                icon!,
                size: 56,
                color: t.brand,
                duotoneSecondaryColor: t.stamp,
              ));
    return Padding(
      padding: const EdgeInsetsDirectional.all(AppSpace.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (art != null) ...[
            ExcludeSemantics(child: art),
            const SizedBox(height: AppSpace.s16),
          ],
          Text(headline, style: type.titleL),
          const SizedBox(height: AppSpace.s8),
          Text(message, style: type.bodyL.copyWith(color: t.inkMuted)),
          if (action != null) ...[
            const SizedBox(height: AppSpace.s24),
            action!,
          ],
        ],
      ),
    );
  }
}
