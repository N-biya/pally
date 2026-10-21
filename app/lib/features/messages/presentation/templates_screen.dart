import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/features/messages/application/order_messages.dart';
import 'package:parchi/features/messages/application/template_admin.dart';
import 'package:parchi/features/messages/presentation/order_messages_panel.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/templates` (MSG-04, FE §5.17): templates grouped by kind, one
/// language at a time; add custom ones; restore the built-in copy.
class TemplatesScreen extends ConsumerWidget {
  const TemplatesScreen({super.key});

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ConfirmDestructiveSheet.show(
      context,
      title: l10n.tplRestoreTitle,
      message: l10n.tplRestoreBody,
      confirmLabel: l10n.tplRestore,
    );
    if (!ok) return;
    await ref.read(templateAdminProvider).restoreDefaults();
    messenger.showSnackBar(SnackBar(content: Text(l10n.tplRestored)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final language = ref.watch(messageLanguageProvider);
    final all = ref.watch(templatesProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.moreTemplates),
        actions: [
          IconButton(
            tooltip: l10n.tplRestore,
            icon: const Icon(PhosphorIconsRegular.arrowCounterClockwise),
            onPressed: () => unawaited(_restore(context, ref)),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          child: ParchiButton(
            label: l10n.tplNew,
            expand: true,
            icon: const Icon(PhosphorIconsRegular.plus),
            onPressed: () =>
                unawaited(context.push(Routes.templateNew(language))),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          Wrap(
            spacing: AppSpace.s8,
            children: [
              for (final lang in templateLanguages)
                ChoiceChip(
                  label: Text(languageLabel(lang, l10n)),
                  selected: lang == language,
                  onSelected: (_) => unawaited(
                    ref.read(messageLanguageProvider.notifier).set(lang),
                  ),
                ),
            ],
          ),
          if (all.isEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSpace.s16),
              child: Text(l10n.msgNoTemplates, style: context.type.bodyM),
            ),
          for (final kind in TemplateKind.values) ...[
            if (all.any((t) => t.kind == kind && t.language == language)) ...[
              SectionHeader(kind.label(l10n)),
              for (final t in all)
                if (t.kind == kind && t.language == language)
                  ListTile(
                    contentPadding: EdgeInsetsDirectional.zero,
                    title: Text(t.title),
                    subtitle: Text(
                      t.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => unawaited(context.push(Routes.template(t.id))),
                  ),
            ],
          ],
        ],
      ),
    );
  }
}
