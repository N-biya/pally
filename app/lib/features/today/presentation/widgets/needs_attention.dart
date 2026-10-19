import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/directional_icon.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/today/application/today.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Only rendered when something needs the seller (FE §5.4).
class NeedsAttention extends StatelessWidget {
  const NeedsAttention({
    required this.attention,
    required this.onDrafts,
    required this.onOverdue,
    required this.onTomorrow,
    super.key,
  });

  final Attention attention;
  final VoidCallback onDrafts;
  final VoidCallback onOverdue;
  final VoidCallback onTomorrow;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    Widget row(IconData icon, String text, VoidCallback onTap) => ListTile(
      contentPadding: EdgeInsetsDirectional.zero,
      leading: Icon(icon, color: t.stamp),
      title: Text(text),
      trailing: const DirectionalIcon(PhosphorIconsRegular.caretRight),
      onTap: onTap,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.needsAttention),
        if (attention.drafts > 0)
          row(
            PhosphorIconsRegular.tray,
            l10n.attnDrafts(attention.drafts),
            onDrafts,
          ),
        if (attention.overdue > 0)
          row(
            PhosphorIconsRegular.warningCircle,
            l10n.attnOverdue(attention.overdue),
            onOverdue,
          ),
        if (attention.tomorrowUnconfirmed > 0)
          row(
            PhosphorIconsRegular.calendarCheck,
            l10n.attnTomorrow(attention.tomorrowUnconfirmed),
            onTomorrow,
          ),
      ],
    );
  }
}
