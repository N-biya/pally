import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/messaging.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/customers/data/customer_summaries.dart';
import 'package:parchi/features/customers/data/win_back_queries.dart';
import 'package:parchi/features/customers/domain/win_back.dart';
import 'package:parchi/features/customers/presentation/widgets/win_back_queue.dart';
import 'package:parchi/features/messages/application/order_messages.dart';
import 'package:parchi/features/messages/presentation/order_messages_panel.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Customers → "Bring customers back" (GROW-03, FE §12.5): pick a list
/// (a season such as last Eid, regulars, not seen in 60 days) and a
/// message, then send one by one.
class WinBackScreen extends ConsumerStatefulWidget {
  const WinBackScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<WinBackScreen> createState() => _WinBackScreenState();
}

class _WinBackScreenState extends ConsumerState<WinBackScreen> {
  WinBackSegment? _segment;
  DateTimeRange? _season;
  MessageTemplate? _template;
  List<CustomerSummary>? _queue;

  static final _ymd = DateFormat('yyyy-MM-dd');

  /// A picked calendar day, pinned so the Karachi formatter keeps it.
  static DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  List<CustomerSummary> _members(WinBackSegment s) => winBackCustomers(
    s,
    ref.watch(customerSummariesProvider).value ?? const [],
    now: widget.clock(),
    orderDays: ref.watch(orderDaysProvider).value ?? const [],
    season: _season == null
        ? null
        : (start: _ymd.format(_season!.start), end: _ymd.format(_season!.end)),
  );

  Future<void> _pickSeason() async {
    final now = widget.clock();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
      initialDateRange: _season,
    );
    if (range == null) return;
    setState(() {
      _season = range;
      _segment = WinBackSegment.season;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final queue = _queue;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.winBackTitle)),
      body: queue != null
          ? WinBackQueue(customers: queue, template: _template!)
          : _setup(context),
    );
  }

  Widget _setup(BuildContext context) {
    final l10n = context.l10n;
    final templates = [
      for (final t in ref.watch(templatesProvider).value ?? <MessageTemplate>[])
        if (t.kind == TemplateKind.winBack || t.kind == TemplateKind.custom) t,
    ];
    final template =
        _template ??
        pickTemplate(
          templates,
          TemplateKind.winBack,
          ref.watch(messageLanguageProvider),
        );
    final members = _segment == null ? null : _members(_segment!);

    Widget option(WinBackSegment s, String title, {String? subtitle}) {
      final count = s == WinBackSegment.season && _season == null
          ? null
          : _members(s).length;
      return RadioListTile<WinBackSegment>(
        value: s,
        title: Text(title),
        subtitle: Text(
          [
            ?subtitle,
            if (count != null) l10n.winBackCount(count),
          ].join(' · '),
        ),
      );
    }

    final season = _season;
    return ListView(
      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSpace.s8),
      children: [
        RadioGroup<WinBackSegment>(
          groupValue: _segment,
          onChanged: (s) {
            if (s == WinBackSegment.season && _season == null) {
              unawaited(_pickSeason());
            } else {
              setState(() => _segment = s);
            }
          },
          child: Column(
            children: [
              option(
                WinBackSegment.season,
                l10n.winBackSeason,
                subtitle: season == null
                    ? l10n.winBackSeasonPick
                    : '${formatDate(_day(season.start), l10n.localeName)} – '
                          '${formatDate(_day(season.end), l10n.localeName)}',
              ),
              if (season != null)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: () => unawaited(_pickSeason()),
                    icon: const Icon(PhosphorIconsRegular.calendarDots),
                    label: Text(l10n.winBackSeasonPick),
                  ),
                ),
              option(WinBackSegment.regulars, l10n.winBackRegulars),
              option(WinBackSegment.notSeen, l10n.winBackNotSeen),
            ],
          ),
        ),
        SectionHeader(l10n.winBackMessage),
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.screen,
          ),
          child: templates.isEmpty
              ? Text(l10n.msgNoTemplates)
              : Wrap(
                  spacing: AppSpace.s8,
                  runSpacing: AppSpace.s8,
                  children: [
                    for (final t in templates)
                      ChoiceChip(
                        label: Text(
                          '${t.title} · ${languageLabel(t.language, l10n)}',
                        ),
                        selected: t.id == template?.id,
                        onSelected: (_) => setState(() => _template = t),
                      ),
                  ],
                ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          child: ParchiButton(
            label: l10n.winBackStart,
            onPressed: members == null || members.isEmpty || template == null
                ? null
                : () => setState(() {
                    _template = template;
                    _queue = members;
                  }),
          ),
        ),
      ],
    );
  }
}
