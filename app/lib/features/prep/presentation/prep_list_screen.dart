import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/day_strip.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/core/widgets/status_stamp.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';
import 'package:parchi/features/prep/application/prep_list.dart';
import 'package:parchi/features/prep/data/prep_checks_repository.dart';
import 'package:parchi/features/prep/domain/prep_aggregation.dart';

/// The day, groups and grouping on screen (for sharing exactly that).
typedef PrepShown = ({DateTime day, List<PrepGroup> groups, bool byWindow});

/// `/today/prep/:date` (PRP-02, FE §5.12): what to make for a day, with
/// tick-off, NEW stamps, notes, and grouping/new-order toggles.
class PrepListScreen extends ConsumerStatefulWidget {
  const PrepListScreen({
    required this.day,
    this.footer,
    this.now,
    super.key,
  });

  /// Karachi day as UTC midnight.
  final DateTime day;

  /// Fixed clock for tests (the day strip's "Today").
  final DateTime? now;

  /// Bottom bar (PRP-03 share), given what is shown.
  final Widget Function(PrepShown shown)? footer;

  @override
  ConsumerState<PrepListScreen> createState() => _PrepListScreenState();
}

class _PrepListScreenState extends ConsumerState<PrepListScreen> {
  late DateTime _day = widget.day;
  bool _byWindow = false;
  bool _includeNew = true;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final groups =
        ref
            .watch(
              prepListProvider((
                day: _day,
                includeNew: _includeNew,
                byWindow: _byWindow,
              )),
            )
            .value ??
        const <PrepGroup>[];
    final checked = ref.watch(prepChecksProvider(_day)).value ?? const {};
    final footer = widget.footer;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.prepTitle),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(92),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s8),
            child: DayStrip(
              selected: _day,
              today: widget.now,
              onSelected: (d) => setState(() => _day = d),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          Wrap(
            spacing: AppSpace.s8,
            children: [
              FilterChip(
                label: Text(l10n.prepGroupByTime),
                selected: _byWindow,
                onSelected: (v) => setState(() => _byWindow = v),
              ),
              FilterChip(
                label: Text(l10n.prepIncludeNew),
                selected: _includeNew,
                onSelected: (v) => setState(() => _includeNew = v),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s8),
          if (groups.isEmpty)
            EmptyState(
              illustration: const AppIllustration(Illustration.prepEmpty),
              headline: l10n.prepEmpty,
              message: l10n.prepEmptyBody,
            ),
          for (final g in groups) ...[
            if (_byWindow)
              SectionHeader(
                g.anyTime
                    ? l10n.prepAnyTime
                    : formatWindowMinutes(g.start!, g.end, l10n.localeName),
              ),
            for (final line in g.lines)
              PrepRow(
                line: line,
                checked: checked.contains(line.key),
                onChanged: (v) => unawaited(
                  ref
                      .read(prepChecksRepositoryProvider)
                      .set(_day, line.key, checked: v),
                ),
              ),
          ],
        ],
      ),
      bottomNavigationBar: footer == null || groups.isEmpty
          ? null
          : footer((day: _day, groups: groups, byWindow: _byWindow)),
    );
  }
}

/// One aggregate: tick box, big quantity, item — variant (struck through
/// when ticked), NEW stamp, and the orders' notes.
class PrepRow extends StatelessWidget {
  const PrepRow({
    required this.line,
    required this.checked,
    required this.onChanged,
    super.key,
  });

  final PrepLine line;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final title = line.variantName == null
        ? line.name
        : '${line.name} — ${line.variantName}';
    return InkWell(
      onTap: () => onChanged(!checked),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(vertical: AppSpace.s8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: checked,
              semanticLabel: context.l10n.prepTick(title),
              onChanged: (v) => onChanged(v ?? false),
            ),
            SizedBox(
              width: 56,
              child: Ltr(
                child: Text(
                  formatQuantity(line.quantity),
                  textAlign: TextAlign.end,
                  style: type.numL.copyWith(
                    color: checked ? t.inkFaint : t.ink,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 200),
                    style: type.bodyL.copyWith(
                      color: checked ? t.inkFaint : t.ink,
                      decoration: checked
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                    ),
                    child: Text(title),
                  ),
                  if (line.fromNew)
                    const Padding(
                      padding: EdgeInsetsDirectional.only(top: AppSpace.s4),
                      child: StatusStamp(OrderStatus.newOrder),
                    ),
                  for (final n in line.notes)
                    Text(
                      '#${n.orderNumber}  “${n.note}”',
                      style: type.caption.copyWith(color: t.inkMuted),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
