import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/directional_icon.dart';
import 'package:parchi/dev/dev_routes.dart';
import 'package:parchi/features/auth/application/sign_out.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// More tab (FE §4): Catalog, Insights, Templates, Settings, and sign out.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final ok = await ConfirmDestructiveSheet.show(
      context,
      title: l10n.authSignOutConfirmTitle,
      message: l10n.authSignOutConfirmBody,
      confirmLabel: l10n.authSignOut,
    );
    if (ok) await ref.read(signOutServiceProvider).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final t = context.tokens;
    Widget link(IconData icon, String label, String path) => ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: const DirectionalIcon(PhosphorIconsRegular.caretRight),
      onTap: () => unawaited(context.push(path)),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabMore)),
      body: ListView(
        children: [
          link(
            PhosphorIconsRegular.tray,
            l10n.reqTitle,
            Routes.requests,
          ),
          link(
            PhosphorIconsRegular.storefront,
            l10n.moreCatalog,
            Routes.catalog,
          ),
          link(
            PhosphorIconsRegular.chartBar,
            l10n.moreInsights,
            Routes.insights,
          ),
          link(
            PhosphorIconsRegular.shoppingCart,
            l10n.shoppingTitle,
            Routes.shoppingList,
          ),
          link(
            PhosphorIconsRegular.receipt,
            l10n.moreExpenses,
            Routes.expenses,
          ),
          link(
            PhosphorIconsRegular.chatText,
            l10n.moreTemplates,
            Routes.templates,
          ),
          link(PhosphorIconsRegular.gear, l10n.moreSettings, Routes.settings),
          if (kDebugMode)
            // Debug-only developer tool; never shipped, so not localized.
            link(
              PhosphorIconsRegular.palette,
              'Component gallery',
              DevRoutes.gallery,
            ),
          const Divider(),
          ListTile(
            leading: Icon(PhosphorIconsRegular.signOut, color: t.danger),
            title: Text(l10n.authSignOut, style: TextStyle(color: t.danger)),
            onTap: () => unawaited(_signOut(context, ref)),
          ),
        ],
      ),
    );
  }
}
