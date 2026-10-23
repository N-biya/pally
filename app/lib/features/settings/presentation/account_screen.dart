import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/directional_icon.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/features/auth/application/sign_out.dart';
import 'package:parchi/features/auth/data/auth_repository.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/settings/account` (FE §5.18): who is signed in, sign out, and the way
/// into account deletion (danger).
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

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
    final email = ref.watch(authRepositoryProvider).currentUser?.email;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsAccount)),
      body: ListView(
        children: [
          if (email != null)
            ListTile(
              leading: const Icon(PhosphorIconsRegular.userCircle),
              title: Text(l10n.accountSignedInAs, style: context.type.label),
              subtitle: Ltr(child: Text(email)),
            ),
          const Divider(),
          ListTile(
            leading: const Icon(PhosphorIconsRegular.signOut),
            title: Text(l10n.authSignOut),
            onTap: () => unawaited(_signOut(context, ref)),
          ),
          ListTile(
            leading: Icon(PhosphorIconsRegular.trash, color: t.danger),
            title: Text(
              l10n.accountDelete,
              style: TextStyle(color: t.danger),
            ),
            trailing: DirectionalIcon(
              PhosphorIconsRegular.caretRight,
              color: t.danger,
            ),
            onTap: () => unawaited(context.push(Routes.settingsAccountDelete)),
          ),
        ],
      ),
    );
  }
}
