import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';

enum ParchiButtonVariant {
  /// Ink fill: the normal main action.
  primary,

  /// Stamp fill: the single most important action, max one per screen.
  stamp,

  /// Outlined with `rule`.
  secondary,

  /// Text only.
  text,

  /// Danger fill: destructive confirmations only (always with icon + text).
  danger,
}

/// App button (FE §3.7): 52 high, radius 12, `label` style. While
/// [loading] it shows a spinner, keeps its width and ignores taps.
class ParchiButton extends StatelessWidget {
  const ParchiButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.variant = ParchiButtonVariant.primary,
    this.icon,
    this.loading = false,
    this.expand = false,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final ParchiButtonVariant variant;
  final Widget? icon;
  final bool loading;

  /// Fill the available width.
  final bool expand;

  static const double height = 52;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (bg, fg) = switch (variant) {
      ParchiButtonVariant.primary => (t.ink, t.paperRaised),
      ParchiButtonVariant.stamp => (t.stamp, t.onStamp),
      ParchiButtonVariant.danger => (t.danger, t.paper),
      ParchiButtonVariant.secondary || ParchiButtonVariant.text => (
        null,
        t.ink,
      ),
    };

    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(64, height)),
      padding: const WidgetStatePropertyAll(
        EdgeInsetsDirectional.symmetric(horizontal: AppSpace.s20),
      ),
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.button)),
        ),
      ),
      textStyle: WidgetStatePropertyAll(context.type.label),
      elevation: const WidgetStatePropertyAll(0),
      backgroundColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.disabled) && bg != null ? t.paperSunken : bg,
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.disabled) && !loading ? t.inkFaint : fg,
      ),
      side: variant == ParchiButtonVariant.secondary
          ? WidgetStatePropertyAll(BorderSide(color: t.rule))
          : null,
      overlayColor: WidgetStatePropertyAll(fg.withValues(alpha: 0.08)),
    );

    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[icon!, const SizedBox(width: AppSpace.s8)],
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );

    final child = Stack(
      alignment: Alignment.center,
      children: [
        // Keeps the label's width while loading.
        Visibility.maintain(visible: !loading, child: content),
        if (loading)
          SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: fg,
              semanticsLabel: context.l10n.loading,
            ),
          ),
      ],
    );

    final onTap = loading ? null : onPressed;
    final button = switch (variant) {
      ParchiButtonVariant.secondary => OutlinedButton(
        onPressed: onTap,
        style: style,
        child: child,
      ),
      ParchiButtonVariant.text => TextButton(
        onPressed: onTap,
        style: style,
        child: child,
      ),
      _ => FilledButton(onPressed: onTap, style: style, child: child),
    };
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
