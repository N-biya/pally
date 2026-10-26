import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/config/preferences.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Set when onboarding finishes; Today opens the tour once and clears it.
const tutorialPendingKey = 'tutorial.pending';

/// Opens the tour if onboarding just finished (called by Today).
void maybeStartTutorial(BuildContext context, WidgetRef ref) {
  try {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getBool(tutorialPendingKey) != true) return;
    unawaited(prefs.setBool(tutorialPendingKey, false));
    unawaited(context.push(Routes.tutorial));
  } on Object {
    // No prefs (tests): no tour.
  }
}

typedef _Step = ({IconData icon, String title, String body, String? route});

/// `/tutorial`: a short guided tour for first-time sellers. Each step can
/// open the real screen ("Show me"); replayable from Settings.
class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  List<_Step> _steps(AppLocalizations l10n) => [
    (
      icon: PhosphorIconsRegular.handWaving,
      title: l10n.tourWelcomeTitle,
      body: l10n.tourWelcomeBody,
      route: null,
    ),
    (
      icon: PhosphorIconsRegular.shareFat,
      title: l10n.tourCaptureTitle,
      body: l10n.tourCaptureBody,
      route: Routes.capturePaste,
    ),
    (
      icon: PhosphorIconsRegular.sun,
      title: l10n.tourTodayTitle,
      body: l10n.tourTodayBody,
      route: Routes.today,
    ),
    (
      icon: PhosphorIconsRegular.storefront,
      title: l10n.tourCatalogTitle,
      body: l10n.tourCatalogBody,
      route: Routes.catalog,
    ),
    (
      icon: PhosphorIconsRegular.money,
      title: l10n.tourPaymentsTitle,
      body: l10n.tourPaymentsBody,
      route: Routes.orders,
    ),
    (
      icon: PhosphorIconsRegular.globe,
      title: l10n.tourPageTitle,
      body: l10n.tourPageBody,
      route: Routes.settingsOrderPage,
    ),
    (
      icon: PhosphorIconsRegular.chartBar,
      title: l10n.tourInsightsTitle,
      body: l10n.tourInsightsBody,
      route: Routes.insights,
    ),
  ];

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.today);
    }
  }

  void _showMe(String route) {
    _close();
    if (route != Routes.today) unawaited(context.push(route));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    final steps = _steps(l10n);
    final last = _index == steps.length - 1;
    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(onPressed: _close, child: Text(l10n.tourSkip)),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _index = i),
                children: [
                  for (final s in steps)
                    Padding(
                      padding: const EdgeInsetsDirectional.all(AppSpace.s24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(s.icon, size: 72, color: t.brand),
                          const SizedBox(height: AppSpace.s24),
                          Text(
                            s.title,
                            style: context.type.titleL,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppSpace.s12),
                          Text(
                            s.body,
                            style: context.type.bodyL,
                            textAlign: TextAlign.center,
                          ),
                          if (s.route != null) ...[
                            const SizedBox(height: AppSpace.s24),
                            ParchiButton(
                              label: l10n.tourShowMe,
                              variant: ParchiButtonVariant.secondary,
                              icon: const Icon(
                                PhosphorIconsRegular.handPointing,
                              ),
                              onPressed: () => _showMe(s.route!),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < steps.length; i++)
                  Container(
                    margin: const EdgeInsetsDirectional.all(AppSpace.s4),
                    width: i == _index ? 18 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _index ? t.brand : t.rule,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsetsDirectional.all(AppSpace.screen),
              child: ParchiButton(
                label: last ? l10n.tourDone : l10n.tourNext,
                expand: true,
                onPressed: last
                    ? _close
                    : () => unawaited(
                        _pages.nextPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
