import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/offscreen_render.dart';
import 'package:parchi/core/utils/share.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';
import 'package:parchi/features/prep/application/prep_share.dart';
import 'package:parchi/features/prep/domain/prep_aggregation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// "Share list" (PRP-03): a kitchen-ticket picture or plain text, through
/// the system share sheet (WhatsApp to a helper, usually).
class PrepShareBar extends ConsumerStatefulWidget {
  const PrepShareBar({
    required this.day,
    required this.groups,
    required this.byWindow,
    this.renderImage = renderToPng,
    this.tempDir = getTemporaryDirectory,
    super.key,
  });

  final DateTime day;
  final List<PrepGroup> groups;
  final bool byWindow;

  /// Swappable for tests (real rendering needs a GPU-backed view).
  final Future<List<int>> Function(Widget ticket, {required double width})
  renderImage;

  /// Where the picture is written before sharing.
  final Future<Directory> Function() tempDir;

  @override
  ConsumerState<PrepShareBar> createState() => _PrepShareBarState();
}

class _PrepShareBarState extends ConsumerState<PrepShareBar> {
  bool _busy = false;

  Future<void> _shareText() => ref.read(sharerProvider)(
    text: prepListText(
      widget.day,
      widget.groups,
      context.l10n,
      byWindow: widget.byWindow,
    ),
    files: const [],
  );

  Future<void> _shareImage() async {
    setState(() => _busy = true);
    try {
      final ticket = Theme(
        data: Theme.of(context),
        child: Directionality(
          textDirection: Directionality.of(context),
          child: PrepTicket(
            day: widget.day,
            groups: widget.groups,
            byWindow: widget.byWindow,
            l10n: context.l10n,
          ),
        ),
      );
      final png = await widget.renderImage(ticket, width: 360);
      final dir = await widget.tempDir();
      final day = widget.day.toIso8601String().substring(0, 10);
      final file = File('${dir.path}/prep-$day.png');
      await file.writeAsBytes(png);
      await ref.read(sharerProvider)(files: [file.path]);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        child: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy ? null : () => unawaited(_shareImage()),
                icon: const Icon(PhosphorIconsRegular.image),
                label: Text(l10n.prepShareImage),
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => unawaited(_shareText()),
                icon: const Icon(PhosphorIconsRegular.textAa),
                label: Text(l10n.prepShareText),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The prep list as a kitchen ticket: paper, mono quantities, dashed rules.
class PrepTicket extends StatelessWidget {
  const PrepTicket({
    required this.day,
    required this.groups,
    required this.byWindow,
    required this.l10n,
    super.key,
  });

  final DateTime day;
  final List<PrepGroup> groups;
  final bool byWindow;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final rule = Text(
      '- ' * 30,
      maxLines: 1,
      overflow: TextOverflow.clip,
      style: type.numS.copyWith(color: t.inkFaint),
    );
    return Container(
      color: t.paperRaised,
      padding: const EdgeInsetsDirectional.all(AppSpace.s16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.prepTitle, style: type.titleL),
          Text(formatDate(day, l10n.localeName), style: type.bodyM),
          rule,
          for (final g in groups) ...[
            if (byWindow)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: AppSpace.s8),
                child: Text(
                  g.anyTime
                      ? l10n.prepAnyTime
                      : formatWindowMinutes(g.start!, g.end, l10n.localeName),
                  style: type.label,
                ),
              ),
            for (final line in g.lines)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: AppSpace.s4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 48,
                      child: Ltr(
                        child: Text(
                          formatQuantity(line.quantity),
                          textAlign: TextAlign.end,
                          style: type.numM,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpace.s8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            [
                              line.name,
                              if (line.variantName case final v?) '— $v',
                              if (line.fromNew) '(${l10n.prepNewTag})',
                            ].join(' '),
                            style: type.bodyM,
                          ),
                          for (final n in line.notes)
                            Text(
                              '#${n.orderNumber} “${n.note}”',
                              style: type.caption,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
          rule,
        ],
      ),
    );
  }
}
