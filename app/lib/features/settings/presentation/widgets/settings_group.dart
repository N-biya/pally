import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/directional_icon.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// A titled block of [SettingsRow]s on one raised paper panel with hairline
/// rules between rows, like a page section in a ledger.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({required this.rows, super.key, this.title});

  final String? title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.screen,
        AppSpace.s20,
        AppSpace.screen,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title case final title?)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpace.s4,
                bottom: AppSpace.s8,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: context.type.label.copyWith(color: t.inkMuted),
                ),
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: t.paperRaised,
              borderRadius: BorderRadius.circular(AppRadius.slip),
              border: Border.all(color: t.rule),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.slip),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: [
                    for (final (i, row) in rows.indexed) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          thickness: 1,
                          indent: AppSpace.s16 + _iconBox + AppSpace.s16,
                          color: t.rule,
                        ),
                      row,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const double _iconBox = 36;

/// One settings entry: tinted icon, title (and optional subtitle), current
/// value in `inkMuted`, and a chevron that mirrors in RTL.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    required this.icon,
    required this.title,
    required this.path,
    super.key,
    this.subtitle,
    this.value,
  });

  final IconData icon;
  final String title;
  final String path;
  final String? subtitle;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListTile(
      contentPadding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpace.s16,
        vertical: AppSpace.s4,
      ),
      leading: Container(
        width: _iconBox,
        height: _iconBox,
        decoration: BoxDecoration(
          color: t.brandSoft,
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        child: Icon(icon, size: 20, color: t.ink),
      ),
      title: Text(title),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: context.type.caption.copyWith(color: t.inkMuted),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value case final v?)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Text(
                v,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodyM.copyWith(color: t.inkMuted),
              ),
            ),
          const SizedBox(width: AppSpace.s4),
          DirectionalIcon(
            PhosphorIconsRegular.caretRight,
            color: t.inkFaint,
            size: 18,
          ),
        ],
      ),
      onTap: () => unawaited(context.push(path)),
    );
  }
}
