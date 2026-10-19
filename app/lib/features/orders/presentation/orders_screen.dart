import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/core/widgets/money_text.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/presentation/widgets/order_slip_tile.dart';
import 'package:parchi/features/orders/presentation/widgets/orders_filter_bar.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

enum _View { upcoming, all }

/// Orders tab (ORD-03, FE §5.5): Upcoming / All grouped by day, filter
/// chips, search; Calendar opens ORD-04's month view.
class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key, this.now});

  /// For tests: "today" and overdue checks.
  final DateTime? now;

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  _View _view = _View.upcoming;
  OrdersFilter _filter = const OrdersFilter();
  bool _searching = false;

  static const List<OrderStatus> _openStatuses = [
    OrderStatus.newOrder,
    OrderStatus.confirmed,
    OrderStatus.preparing,
    OrderStatus.ready,
    OrderStatus.outForDelivery,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final upcoming = _view == _View.upcoming;
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? ParchiInput(
                label: l10n.ordersSearchOpen,
                hint: l10n.ordersSearch,
                onChanged: (q) =>
                    setState(() => _filter = _filter.copyWith(query: q)),
              )
            : Text(l10n.ordersTitle),
        toolbarHeight: _searching ? 96 : kToolbarHeight,
        actions: [
          IconButton(
            tooltip: l10n.ordersSearchOpen,
            icon: Icon(
              _searching
                  ? PhosphorIconsRegular.x
                  : PhosphorIconsRegular.magnifyingGlass,
            ),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) _filter = _filter.copyWith(query: '');
            }),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpace.screen,
              vertical: AppSpace.s8,
            ),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<_View?>(
                segments: [
                  ButtonSegment(
                    value: _View.upcoming,
                    label: Text(l10n.ordersUpcoming),
                  ),
                  ButtonSegment(value: _View.all, label: Text(l10n.ordersAll)),
                  ButtonSegment(
                    value: null,
                    label: Text(l10n.ordersCalendar),
                  ),
                ],
                selected: {_view},
                onSelectionChanged: (s) {
                  final v = s.first;
                  if (v == null) {
                    unawaited(context.push(Routes.ordersCalendar));
                  } else {
                    setState(() => _view = v);
                  }
                },
              ),
            ),
          ),
          OrdersFilterBar(
            filter: _filter,
            statuses: upcoming ? _openStatuses : OrderStatus.values,
            onChanged: (f) => setState(() => _filter = f),
          ),
          Expanded(
            child: switch (ref.watch(orderEntriesProvider)) {
              AsyncData(:final value) => _list(context, value, upcoming),
              AsyncError() => Center(child: Text(l10n.authErrUnknown)),
              _ => const Center(child: CircularProgressIndicator()),
            },
          ),
        ],
      ),
    );
  }

  Widget _list(BuildContext context, List<OrderEntry> all, bool upcoming) {
    final l10n = context.l10n;
    if (all.isEmpty) {
      // Scrolls so short (landscape) screens don't overflow.
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(
            illustration: const AppIllustration(Illustration.emptyOrders),
            headline: l10n.ordersEmptyTitle,
            message: '${l10n.ordersEmptyBody}\n\n${l10n.captureTip}',
            action: ParchiButton(
              label: l10n.orderFormNew,
              icon: const Icon(PhosphorIconsRegular.plus),
              onPressed: () => unawaited(context.push(Routes.newOrder)),
            ),
          ),
        ),
      );
    }
    final groups = groupByDay(
      [
        for (final e in all)
          if (_filter.matches(e)) e,
      ],
      upcoming: upcoming,
    );
    if (groups.isEmpty) {
      // Scrolls so short (landscape) screens don't overflow.
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(
            icon: PhosphorIconsDuotone.receipt,
            headline: _filter.isEmpty
                ? l10n.ordersUpcomingEmpty
                : l10n.ordersNoMatches,
            message: '',
            action: _filter.isEmpty
                ? null
                : ParchiButton(
                    label: l10n.ordersClearFilters,
                    variant: ParchiButtonVariant.secondary,
                    onPressed: () =>
                        setState(() => _filter = const OrdersFilter()),
                  ),
          ),
        ),
      );
    }
    // Flattened rows so ListView.builder stays lazy with thousands.
    final rows = <Object>[
      for (final g in groups) ...[g, ...g.entries],
    ];
    return ListView.builder(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.screen,
        0,
        AppSpace.screen,
        AppSpace.s56 + AppSpace.s40,
      ),
      itemCount: rows.length,
      itemBuilder: (context, i) => switch (rows[i]) {
        final DayGroup g => SectionHeader(
          _dayTitle(context, g),
          trailing: MoneyText(g.totalPaisa),
        ),
        final OrderEntry e => Padding(
          padding: const EdgeInsetsDirectional.only(
            bottom: AppSpace.betweenSlips,
          ),
          child: OrderSlipTile(
            key: ValueKey(e.order.id),
            entry: e,
            now: widget.now,
          ),
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }

  String _dayTitle(BuildContext context, DayGroup g) {
    final l10n = context.l10n;
    final count = l10n.ordersCount(g.entries.length);
    final day = g.day;
    if (day == null) return '${l10n.ordersNoDate} · $count';
    final date = formatDate(day, l10n.localeName);
    final rel = relativeDayLabel(day, l10n, now: widget.now);
    return rel == date ? '$date · $count' : '$rel · $date · $count';
  }
}
