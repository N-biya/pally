import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/settings/ai_settings.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:parchi/features/onboarding/application/onboarding.dart';
import 'package:parchi/features/onboarding/presentation/widgets/onboarding_scaffold.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Onboarding step 4 (ONB-03, SEC §6): an honest explanation of what is
/// sent to the AI, the "Use AI to read orders" toggle (default on), then a
/// READY stamp before going to Today.
class AiPrivacyScreen extends ConsumerStatefulWidget {
  const AiPrivacyScreen({super.key});

  @override
  ConsumerState<AiPrivacyScreen> createState() => _AiPrivacyScreenState();
}

class _AiPrivacyScreenState extends ConsumerState<AiPrivacyScreen> {
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    return _done ? const _ReadyView() : _explainer(context);
  }

  Widget _explainer(BuildContext context) {
    final l10n = context.l10n;
    final enabled = ref.watch(aiReadingEnabledProvider);
    Widget point(IconData icon, String text) => Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: context.tokens.brand),
          const SizedBox(width: AppSpace.s12),
          Expanded(child: Text(text, style: context.type.bodyL)),
        ],
      ),
    );

    return OnboardingScaffold(
      step: 4,
      title: l10n.onbAiTitle,
      bottom: ParchiButton(
        label: l10n.onbGotIt,
        expand: true,
        onPressed: () => setState(() => _done = true),
      ),
      body: [
        point(PhosphorIconsRegular.paperPlaneTilt, l10n.onbAiBody1),
        point(PhosphorIconsRegular.eyeSlash, l10n.onbAiBody2),
        point(PhosphorIconsRegular.warningCircle, l10n.onbAiBody3),
        point(PhosphorIconsRegular.checkCircle, l10n.onbAiBody4),
        SwitchListTile(
          contentPadding: EdgeInsetsDirectional.zero,
          title: Text(l10n.onbAiToggle, style: context.type.label),
          value: enabled,
          onChanged: (v) => unawaited(
            ref.read(aiReadingEnabledProvider.notifier).set(enabled: v),
          ),
        ),
      ],
    );
  }
}

/// "Celebratory but calm": a READY stamp presses onto a blank slip.
class _ReadyView extends ConsumerWidget {
  const _ReadyView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final t = context.tokens;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: double.infinity,
                height: 160,
                decoration: BoxDecoration(
                  color: t.paperRaised,
                  border: Border.all(color: t.rule),
                  borderRadius: BorderRadius.circular(AppRadius.slip),
                ),
                alignment: Alignment.center,
                child: Transform.scale(
                  scale: 1.6,
                  child: const StatusStamp(
                    OrderStatus.ready,
                    pressOnMount: true,
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.s24),
              Text(l10n.onbReadyTitle, style: context.type.titleL),
              const Spacer(),
              ParchiButton(
                label: l10n.onbGoToday,
                variant: ParchiButtonVariant.stamp,
                expand: true,
                onPressed: () => ref.read(onboardingServiceProvider).finish(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
