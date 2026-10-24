import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/business.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/catalog/application/catalog_list.dart';
import 'package:parchi/features/catalog/data/product_repository.dart';
import 'package:parchi/features/order_page/presentation/widgets/order_page_link.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Settings → Order page (WEB-01, FE §12.1): on/off, link, pause, intro,
/// notice and cutoff, and which products customers see.
class OrderPageScreen extends ConsumerWidget {
  const OrderPageScreen({super.key, this.now});

  /// Fixed clock for tests.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final business = ref.watch(currentBusinessProvider).value;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.pageTitle)),
      body: business == null
          ? const Center(child: CircularProgressIndicator())
          : _Body(business: business, now: now ?? DateTime.now()),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.business, required this.now});

  final Business business;
  final DateTime now;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  late final _intro = TextEditingController(
    text: widget.business.pageSettings['intro'] as String? ?? '',
  );
  late final _notice = TextEditingController(
    text: '${widget.business.pageSettings['minNoticeHours'] ?? ''}',
  );
  bool _dirty = false;

  Business get b => widget.business;

  @override
  void dispose() {
    _intro.dispose();
    _notice.dispose();
    super.dispose();
  }

  Future<void> _update(Business next) =>
      ref.read(businessRepositoryProvider).update(next);

  Future<void> _saveDetails() async {
    final intro = _intro.text.trim();
    final notice = int.tryParse(_notice.text.trim());
    await _update(
      b.copyWith(
        pageSettings: {
          ...b.pageSettings,
          'intro': intro.length > 140 ? intro.substring(0, 140) : intro,
          'minNoticeHours': notice?.clamp(0, 24 * 14),
        },
      ),
    );
    if (mounted) setState(() => _dirty = false);
  }

  Future<void> _pickCutoff() async {
    final current = b.pageSettings['cutoff'] as String?;
    final parts = current?.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: parts == null
          ? const TimeOfDay(hour: 18, minute: 0)
          : TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
    );
    if (picked == null) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    await _update(
      b.copyWith(pageSettings: {...b.pageSettings, 'cutoff': '$hh:$mm'}),
    );
  }

  /// Paused until the end of the chosen Karachi day (UTC+5, no DST).
  Future<void> _pause() async {
    final today = karachiDay(widget.now);
    final picked = await showDatePicker(
      context: context,
      helpText: context.l10n.pagePauseUntil,
      initialDate: DateTime(today.year, today.month, today.day),
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked == null) return;
    await _update(
      b.copyWith(
        pagePausedUntil: DateTime.utc(
          picked.year,
          picked.month,
          picked.day + 1,
        ).subtract(const Duration(hours: 5)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final paused =
        b.pagePausedUntil != null && b.pagePausedUntil!.isAfter(widget.now);
    final cutoff = b.pageSettings['cutoff'] as String?;
    final products = ref.watch(catalogEntriesProvider).value ?? const [];
    const gap = SizedBox(height: AppSpace.s12);
    return ListView(
      padding: const EdgeInsetsDirectional.all(AppSpace.screen),
      children: [
        SwitchListTile(
          contentPadding: EdgeInsetsDirectional.zero,
          title: Text(l10n.pageEnabled),
          subtitle: Text(l10n.pageEnabledHint),
          value: b.pageEnabled,
          onChanged: (v) => unawaited(_update(b.copyWith(pageEnabled: v))),
        ),
        gap,
        OrderPageLink(business: b),
        const SizedBox(height: AppSpace.s24),
        if (paused) ...[
          Text(
            l10n.pagePausedUntil(
              formatDate(
                b.pagePausedUntil!.subtract(const Duration(minutes: 1)),
                l10n.localeName,
              ),
            ),
            style: context.type.titleM,
          ),
          ParchiButton(
            label: l10n.pageResume,
            variant: ParchiButtonVariant.secondary,
            onPressed: () =>
                unawaited(_update(b.copyWith(pagePausedUntil: null))),
          ),
        ] else
          ParchiButton(
            label: l10n.pagePause,
            variant: ParchiButtonVariant.secondary,
            icon: const Icon(PhosphorIconsRegular.pause),
            onPressed: () => unawaited(_pause()),
          ),
        SectionHeader(l10n.pageDetails),
        ParchiInput(
          label: l10n.pageIntro,
          hint: l10n.pageIntroHint,
          controller: _intro,
          maxLines: 3,
          onChanged: (_) => setState(() => _dirty = true),
        ),
        gap,
        ParchiInput(
          label: l10n.pageMinNotice,
          controller: _notice,
          keyboardType: TextInputType.number,
          forceLtr: true,
          onChanged: (_) => setState(() => _dirty = true),
        ),
        ListTile(
          contentPadding: EdgeInsetsDirectional.zero,
          leading: const Icon(PhosphorIconsRegular.clock),
          title: Text(l10n.pageCutoff),
          subtitle: Text(cutoff ?? l10n.pageCutoffNone),
          onTap: () => unawaited(_pickCutoff()),
        ),
        if (_dirty)
          ParchiButton(
            label: l10n.save,
            onPressed: () => unawaited(_saveDetails()),
          ),
        SectionHeader(l10n.pageProducts),
        Text(l10n.pageProductsHint, style: context.type.caption),
        for (final e in products)
          if (e.product.isActive)
            SwitchListTile(
              contentPadding: EdgeInsetsDirectional.zero,
              title: Text(e.product.name),
              value: e.product.isPublic,
              onChanged: (v) => unawaited(
                ref
                    .read(productRepositoryProvider)
                    .upsert(e.product.copyWith(isPublic: v)),
              ),
            ),
      ],
    );
  }
}
