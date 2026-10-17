import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/painters.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// How sure the AI is about a parsed value.
enum AiConfidence { high, medium, low, missing }

/// Wraps any input on the review screen with its AI confidence (FE §3.4):
/// - high: no decoration;
/// - medium: `highlight` background + "Check" with an eye icon;
/// - low / missing: also a dashed `warning` border, "Not sure" / "Missing".
///
/// The info button shows the [sourceSnippet] the value came from. The first
/// notification from [editSignal] (e.g. the field's controller) means the
/// seller has confirmed the value, so the highlight clears.
class AiField extends StatefulWidget {
  const AiField({
    required this.confidence,
    required this.child,
    super.key,
    this.sourceSnippet,
    this.editSignal,
  });

  final AiConfidence confidence;
  final Widget child;
  final String? sourceSnippet;
  final Listenable? editSignal;

  @override
  State<AiField> createState() => _AiFieldState();
}

class _AiFieldState extends State<AiField> {
  bool _confirmed = false;

  @override
  void initState() {
    super.initState();
    widget.editSignal?.addListener(_onEdit);
  }

  @override
  void didUpdateWidget(AiField old) {
    super.didUpdateWidget(old);
    if (old.editSignal != widget.editSignal) {
      old.editSignal?.removeListener(_onEdit);
      widget.editSignal?.addListener(_onEdit);
    }
  }

  @override
  void dispose() {
    widget.editSignal?.removeListener(_onEdit);
    super.dispose();
  }

  void _onEdit() {
    if (!_confirmed) setState(() => _confirmed = true);
  }

  @override
  Widget build(BuildContext context) {
    final flagged = !_confirmed && widget.confidence != AiConfidence.high;
    final snippet = widget.sourceSnippet;
    if (!flagged && snippet == null) return widget.child;

    final t = context.tokens;
    final l10n = context.l10n;
    final (icon, label) = switch (widget.confidence) {
      AiConfidence.medium => (PhosphorIconsRegular.eye, l10n.aiCheck),
      AiConfidence.low => (PhosphorIconsRegular.question, l10n.aiNotSure),
      AiConfidence.missing => (PhosphorIconsRegular.warning, l10n.aiMissing),
      AiConfidence.high => (null, null),
    };
    final dashed =
        flagged &&
        (widget.confidence == AiConfidence.low ||
            widget.confidence == AiConfidence.missing);

    final header = Row(
      children: [
        if (flagged && icon != null) ...[
          Icon(icon, size: 16, color: t.onHighlight),
          const SizedBox(width: AppSpace.s4),
          Expanded(
            child: Text(
              label!,
              style: context.type.caption.copyWith(
                color: t.onHighlight,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ] else
          const Spacer(),
        if (snippet != null)
          IconButton(
            icon: const Icon(PhosphorIconsRegular.info, size: 20),
            color: flagged ? t.onHighlight : t.inkMuted,
            tooltip: l10n.aiShowSource,
            onPressed: () => unawaited(_showSource(context, snippet)),
          ),
      ],
    );

    final content = AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 150),
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.s8,
        0,
        AppSpace.s8,
        AppSpace.s8,
      ),
      decoration: BoxDecoration(
        color: flagged ? t.highlight : null,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [header, widget.child],
      ),
    );

    return Semantics(
      hint: flagged ? label : null,
      child: dashed
          ? CustomPaint(
              foregroundPainter: DashedRRectPainter(t.warning),
              child: content,
            )
          : content,
    );
  }

  Future<void> _showSource(BuildContext context, String snippet) =>
      showModalBottomSheet<void>(
        context: context,
        builder: (context) {
          final t = context.tokens;
          final type = context.type;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsetsDirectional.all(AppSpace.s24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(context.l10n.aiFromMessage, style: type.titleM),
                  const SizedBox(height: AppSpace.s12),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: t.paperSunken,
                      borderRadius: BorderRadius.circular(AppRadius.input),
                    ),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.all(AppSpace.s12),
                      child: Text('“$snippet”', style: type.bodyL),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(FlagProperty('confirmed', value: _confirmed));
  }
}
