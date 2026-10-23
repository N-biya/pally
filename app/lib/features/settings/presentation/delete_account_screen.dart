import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/settings/application/account_deletion.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `/settings/account/delete` (SET-07, SEC §9): explain → type the business
/// name → re-authenticate (Google or password) → delete → local wipe. The
/// sign-out at the end moves the router to the sign-in screen.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _name = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _password.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    final outcome = await ref
        .read(accountDeletionProvider)
        .delete(password: _password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = switch (outcome) {
        DeleteOutcome.deleted || DeleteOutcome.cancelled => null,
        DeleteOutcome.wrongPassword => l10n.accountDeleteWrongPassword,
        DeleteOutcome.offline => l10n.accountDeleteOffline,
        DeleteOutcome.reauthRequired ||
        DeleteOutcome.failed => l10n.accountDeleteFailed,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    final businessName = ref.watch(currentBusinessProvider).value?.name ?? '';
    final email =
        ref.watch(accountDeletionProvider).method == SignInMethod.email;
    final nameOk =
        businessName.isNotEmpty &&
        _name.text.trim().toLowerCase() == businessName.trim().toLowerCase();
    final ready = nameOk && (!email || _password.text.isNotEmpty);

    Widget point(String text) => Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(PhosphorIconsRegular.x, size: 20, color: t.danger),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: Text(text, style: context.type.bodyL)),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.accountDelete)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          Text(l10n.accountDeleteTitle, style: context.type.titleM),
          const SizedBox(height: AppSpace.s12),
          point(l10n.accountDeleteWhat1),
          point(l10n.accountDeleteWhat2),
          point(l10n.accountDeleteWhat3),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ParchiButton(
              label: l10n.accountDeleteExportFirst,
              variant: ParchiButtonVariant.text,
              onPressed: () => unawaited(context.push(Routes.settingsExport)),
            ),
          ),
          const SizedBox(height: AppSpace.s16),
          ParchiInput(
            label: l10n.accountDeleteTypeName(businessName),
            controller: _name,
            enabled: !_busy,
            textInputAction: email
                ? TextInputAction.next
                : TextInputAction.done,
          ),
          if (email) ...[
            const SizedBox(height: AppSpace.s12),
            ParchiInput(
              label: l10n.accountDeletePassword,
              controller: _password,
              obscureText: true,
              forceLtr: true,
              enabled: !_busy,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
            ),
          ] else ...[
            const SizedBox(height: AppSpace.s8),
            Text(
              l10n.accountDeleteGoogleNote,
              style: context.type.bodyM.copyWith(color: t.inkMuted),
            ),
          ],
          if (_error case final error?) ...[
            const SizedBox(height: AppSpace.s12),
            Text(error, style: context.type.bodyM.copyWith(color: t.danger)),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          child: ParchiButton(
            label: l10n.accountDeleteConfirm,
            variant: ParchiButtonVariant.danger,
            icon: const Icon(PhosphorIconsRegular.trash),
            loading: _busy,
            expand: true,
            onPressed: ready ? () => unawaited(_delete()) : null,
          ),
        ),
      ),
    );
  }
}
