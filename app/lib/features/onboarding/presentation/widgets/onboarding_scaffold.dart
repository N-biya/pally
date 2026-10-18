import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/paper_background.dart';

/// Shared onboarding layout (FE §5.3): slim 4-segment "slip" progress,
/// title, scrollable body, and a bottom action in the thumb zone.
class OnboardingScaffold extends StatelessWidget {
  const OnboardingScaffold({
    required this.step,
    required this.title,
    required this.body,
    required this.bottom,
    super.key,
    this.showBack = false,
  });

  /// 1–4.
  final int step;
  final String title;
  final List<Widget> body;
  final Widget bottom;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: showBack),
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpace.screen,
                ),
                child: OnboardingProgress(step: step),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsetsDirectional.all(AppSpace.screen),
                  children: [
                    Text(title, style: context.type.titleL),
                    const SizedBox(height: AppSpace.s16),
                    ...body,
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.all(AppSpace.screen),
                child: bottom,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Four slip segments; filled up to [step].
class OnboardingProgress extends StatelessWidget {
  const OnboardingProgress({required this.step, super.key});

  final int step;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      label: context.l10n.onbStepOf(step),
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 1; i <= 4; i++) ...[
            if (i > 1) const SizedBox(width: AppSpace.s4),
            Expanded(
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: i <= step ? t.brand : t.paperSunken,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
