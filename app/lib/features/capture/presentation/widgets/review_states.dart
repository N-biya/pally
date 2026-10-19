import 'dart:async';

import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Parsing: a skeleton slip with rotating status lines; "Fill manually
/// instead" is always there (FE §5.8).
class ReviewReading extends StatefulWidget {
  const ReviewReading({required this.onManual, super.key});
  final VoidCallback onManual;

  @override
  State<ReviewReading> createState() => _ReviewReadingState();
}

class _ReviewReadingState extends State<ReviewReading> {
  int _line = 0;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => setState(() => _line++),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    final lines = [
      l10n.reviewReading,
      l10n.reviewReadingItems,
      l10n.reviewReadingDate,
    ];
    Widget bar(double w) => Container(
      height: 14,
      width: w,
      margin: const EdgeInsetsDirectional.only(bottom: AppSpace.s12),
      decoration: BoxDecoration(
        color: t.paperSunken,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
    );
    return ListView(
      padding: const EdgeInsetsDirectional.all(AppSpace.screen),
      children: [
        Container(
          padding: const EdgeInsetsDirectional.all(AppSpace.s16),
          decoration: BoxDecoration(
            color: t.paperRaised,
            border: Border.all(color: t.rule),
            borderRadius: BorderRadius.circular(AppRadius.slip),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [bar(140), bar(220), bar(180), bar(90)],
          ),
        ),
        const SizedBox(height: AppSpace.s16),
        Row(
          children: [
            const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Text(
                lines[_line % lines.length],
                style: context.type.bodyM,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s24),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ParchiButton(
            label: l10n.reviewFillManuallyInstead,
            variant: ParchiButtonVariant.text,
            onPressed: widget.onManual,
          ),
        ),
      ],
    );
  }
}

/// Queued (offline), failed, not-an-order: an explanation and one or two
/// ways forward.
class ReviewMessage extends StatelessWidget {
  const ReviewMessage({
    required this.headline,
    required this.message,
    required this.primary,
    super.key,
    this.secondary,
    this.illustration,
  });

  final String headline;
  final String message;
  final Widget primary;
  final Widget? secondary;
  final Illustration? illustration;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      child: Column(
        children: [
          EmptyState(
            illustration: illustration == null
                ? null
                : AppIllustration(illustration!),
            icon: illustration == null ? PhosphorIconsDuotone.chatCircle : null,
            headline: headline,
            message: message,
            action: primary,
          ),
          ?secondary,
        ],
      ),
    ),
  );
}
