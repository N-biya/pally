import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/sync/sync_controller.dart';
import 'package:parchi/core/widgets/capture_sheet.dart';
import 'package:parchi/core/widgets/offline_banner.dart';
import 'package:parchi/features/capture/presentation/voice_pick.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

List<String> _labels(AppLocalizations l10n) => [
  l10n.tabToday,
  l10n.tabOrders,
  l10n.tabCustomers,
  l10n.tabMore,
];

/// Bottom navigation shell: 4 tabs with a centre "New" button (FE §4).
///
/// Plain Material widgets for now; the notched stamp FAB and themed bar
/// arrive with the design system (DS-06/DS-08).
class AppShell extends ConsumerWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  static const List<(IconData, IconData)> _icons = [
    (PhosphorIconsRegular.sunHorizon, PhosphorIconsFill.sunHorizon),
    (PhosphorIconsRegular.receipt, PhosphorIconsFill.receipt),
    (PhosphorIconsRegular.usersThree, PhosphorIconsFill.usersThree),
    (PhosphorIconsRegular.dotsThreeCircle, PhosphorIconsFill.dotsThreeCircle),
  ];

  void _onTab(int index) => navigationShell.goBranch(
    index,
    initialLocation: index == navigationShell.currentIndex,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(onlineProvider).value == false;
    return Scaffold(
      // Offline: a calm banner on top; the tab's own app bar sits below it.
      body: offline
          ? Column(
              children: [
                const SafeArea(bottom: false, child: OfflineBanner()),
                Expanded(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: navigationShell,
                  ),
                ),
              ],
            )
          : navigationShell,
      floatingActionButton: FloatingActionButton(
        tooltip: context.l10n.newOrder,
        onPressed: () => unawaited(_showCaptureSheet(context, ref)),
        child: const Icon(PhosphorIconsBold.plus),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        child: Row(
          children: [
            for (var i = 0; i < _icons.length; i++) ...[
              if (i == 2) const SizedBox(width: 72),
              Expanded(child: _tab(context, i)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int i) {
    final selected = i == navigationShell.currentIndex;
    final (regular, fill) = _icons[i];
    return Semantics(
      selected: selected,
      button: true,
      child: InkResponse(
        onTap: () => _onTab(i),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(selected ? fill : regular),
            Text(
              _labels(context.l10n)[i],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCaptureSheet(BuildContext context, WidgetRef ref) =>
      CaptureSheet.show(
        context,
        onPaste: () => unawaited(context.push(Routes.capturePaste)),
        onVoice: () => unawaited(recordVoiceNote(context, ref)),
        onManual: () => unawaited(context.push(Routes.newOrder)),
      );
}
