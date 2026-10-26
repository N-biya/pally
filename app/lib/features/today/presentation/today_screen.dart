import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/sync/sync_status.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/day_strip.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/core/widgets/sync_dot.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/orders/presentation/widgets/order_slip_tile.dart';
import 'package:parchi/features/today/application/today.dart';
import 'package:parchi/features/today/presentation/widgets/needs_attention.dart';
import 'package:parchi/features/today/presentation/widgets/today_header.dart';
import 'package:parchi/features/tutorial/tutorial_screen.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Today tab, the home screen (ORD-06, FE §5.4).
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key, this.now});

  /// For tests: the clock.
  final DateTime? now;

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  DateTime get _now => widget.now ?? DateTime.now();
  late DateTime _day = karachiDay(_now);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) maybeStartTutorial(context, ref);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final all = ref.watch(orderEntriesProvider).value ?? const <OrderEntry>[];
    final business = ref.watch(currentBusinessProvider).value;
    final day = ordersForDay(all, _day);
    final attention = attentionFor(
      all,
      drafts: ref.watch(waitingDraftsProvider).value ?? 0,
      now: _now,
    );
    final counts = {
      for (final MapEntry(:key, :value) in entriesByDay(all).entries)
        key: value.length,
    };
    final groups = groupByWindow(day, timeWindowPresets(business));
    final showAttention =
        attention.drafts + attention.overdue + attention.tomorrowUnconfirmed >
        0;
    final today = karachiDay(_now);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: ref.read(syncNowProvider),
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              title: Text(l10n.appTitle),
              actions: [
                InkResponse(
                  onTap: () => unawaited(context.push(Routes.settingsSync)),
                  radius: 24,
                  child: SyncDot(ref.watch(syncStateProvider)),
                ),
                IconButton(
                  tooltip: l10n.ordersSearchOpen,
                  icon: const Icon(PhosphorIconsRegular.magnifyingGlass),
                  onPressed: () => context.go(Routes.orders),
                ),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(92),
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 8),
                  child: DayStrip(
                    selected: _day,
                    today: _now,
                    orderCounts: counts,
                    onSelected: (d) => setState(() => _day = d),
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpace.screen,
                AppSpace.s16,
                AppSpace.screen,
                AppSpace.s56 + AppSpace.s40,
              ),
              sliver: SliverList.list(
                children: [
                  TodayHeader(
                    name: business?.ownerName ?? business?.name ?? '',
                    day: _day,
                    glance: glanceFor(day),
                    now: _now,
                  ),
                  if (showAttention) ...[
                    const SizedBox(height: AppSpace.s8),
                    NeedsAttention(
                      attention: attention,
                      onDrafts: () =>
                          unawaited(context.push(Routes.captureQueue)),
                      onOverdue: () => context.go(Routes.orders),
                      onTomorrow: () => setState(
                        () => _day = today.add(const Duration(days: 1)),
                      ),
                    ),
                  ],
                  if (groups.isEmpty)
                    EmptyState(
                      illustration: const AppIllustration(
                        Illustration.emptyToday,
                      ),
                      headline: _day == today
                          ? l10n.todayEmptyTitle
                          : l10n.dayEmptyTitle(
                              formatDate(_day, l10n.localeName),
                            ),
                      message: _day == today
                          ? l10n.todayEmptyBody
                          : l10n.dayEmptyBody,
                      action: ParchiButton(
                        label: l10n.todayAddOrder,
                        icon: const Icon(PhosphorIconsRegular.plus),
                        onPressed: () =>
                            unawaited(context.push(Routes.newOrder)),
                      ),
                    ),
                  for (final g in groups) ...[
                    SectionHeader(_groupTitle(context, g)),
                    for (final e in g.entries)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          bottom: AppSpace.betweenSlips,
                        ),
                        child: OrderSlipTile(
                          key: ValueKey(e.order.id),
                          entry: e,
                          now: widget.now,
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _groupTitle(BuildContext context, WindowGroup g) {
    final l10n = context.l10n;
    if (g.pickup) return l10n.orderTypePickup;
    final w = g.window;
    if (w == null) return l10n.orderTimeAny;
    final range = formatWindowMinutes(w.start, w.end, l10n.localeName);
    return w.label == null ? range : '${w.label} (${ltrIsolate(range)})';
  }
}
