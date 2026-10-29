import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Text field (FE §3.7): label above (not floating — clearer in Urdu),
/// filled `paperSunken`, no underline, radius 12. Errors show an icon and
/// text, never colour alone. Password fields get a show/hide eye.
class ParchiInput extends StatefulWidget {
  const ParchiInput({
    required this.label,
    super.key,
    this.controller,
    this.hint,
    this.helper,
    this.error,
    this.prefixText,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.maxLines = 1,
    this.forceLtr = false,
    this.obscureText = false,
    this.autofillHints,
    this.style,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? helper;
  final String? error;

  /// Fixed prefix such as `+92`, always shown left-to-right.
  final String? prefixText;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final int? maxLines;

  /// Phones, amounts and codes stay LTR inside Urdu screens (FE §6).
  final bool forceLtr;

  /// Hides the text (passwords).
  final bool obscureText;
  final Iterable<String>? autofillHints;

  /// Text style override (e.g. `numL` for a payment amount).
  final TextStyle? style;

  @override
  State<ParchiInput> createState() => _ParchiInputState();
}

class _ParchiInputState extends State<ParchiInput> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    final ParchiInput(
      :label,
      :controller,
      :hint,
      :helper,
      :error,
      :prefixText,
      :keyboardType,
      :textInputAction,
      :onChanged,
      :onSubmitted,
      :enabled,
      :maxLines,
      :forceLtr,
      :obscureText,
      :autofillHints,
      :style,
    ) = widget;
    final t = context.tokens;
    final type = context.type;
    const radius = BorderRadius.all(Radius.circular(AppRadius.input));
    final hasError = error != null;

    final field = TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      maxLines: obscureText ? 1 : maxLines,
      obscureText: obscureText && !_shown,
      autofillHints: autofillHints,
      style: style ?? type.bodyL,
      textDirection: forceLtr ? TextDirection.ltr : null,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: t.paperSunken,
        hintText: hint,
        hintStyle: type.bodyL.copyWith(color: t.inkFaint),
        prefixIcon: prefixText == null
            ? null
            : Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AppSpace.s12,
                  end: AppSpace.s8,
                ),
                child: Text(
                  prefixText,
                  textDirection: TextDirection.ltr,
                  style: type.bodyL.copyWith(color: t.inkMuted),
                ),
              ),
        prefixIconConstraints: const BoxConstraints(),
        suffixIcon: obscureText
            ? IconButton(
                tooltip: _shown
                    ? context.l10n.inputHidePassword
                    : context.l10n.inputShowPassword,
                icon: Icon(
                  _shown
                      ? PhosphorIconsRegular.eyeSlash
                      : PhosphorIconsRegular.eye,
                  color: t.inkMuted,
                ),
                onPressed: () => setState(() => _shown = !_shown),
              )
            : null,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.s12,
          vertical: AppSpace.s12,
        ),
        border: const OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: hasError ? t.danger : t.ink),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: hasError ? BorderSide(color: t.danger) : BorderSide.none,
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: type.label),
        const SizedBox(height: AppSpace.s8),
        field,
        if (hasError || helper != null) ...[
          const SizedBox(height: AppSpace.s4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasError) ...[
                Icon(
                  PhosphorIconsRegular.warningCircle,
                  size: 16,
                  color: t.danger,
                ),
                const SizedBox(width: AppSpace.s4),
              ],
              Expanded(
                child: Text(
                  error ?? helper!,
                  style: type.caption.copyWith(
                    color: hasError ? t.danger : t.inkMuted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
