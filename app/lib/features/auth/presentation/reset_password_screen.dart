import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/auth/application/auth_state.dart';
import 'package:parchi/features/auth/data/auth_repository.dart';
import 'package:parchi/features/auth/domain/auth_failure.dart';
import 'package:parchi/features/auth/presentation/auth_messages.dart';
import 'package:parchi/features/auth/presentation/widgets/auth_scaffold.dart';

/// `/auth/reset`: asks for an email and sends a reset link; when the link
/// (`parchi://app/auth/reset`) reopens the app in recovery mode, shows the
/// "set a new password" form instead (AUTH-03).
class ResetPasswordScreen extends ConsumerWidget {
  const ResetPasswordScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(passwordRecoveryProvider)
      ? const _NewPasswordForm()
      : const _RequestLinkForm();
}

class _RequestLinkForm extends ConsumerStatefulWidget {
  const _RequestLinkForm();

  @override
  ConsumerState<_RequestLinkForm> createState() => _RequestLinkFormState();
}

class _RequestLinkFormState extends ConsumerState<_RequestLinkForm> {
  final _email = TextEditingController();
  String? _error;
  bool _busy = false;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = context.l10n;
    setState(() => _error = emailError(l10n, _email.text));
    if (_error != null) return;
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).requestPasswordReset(_email.text);
      if (mounted) setState(() => _sent = true);
    } on AuthFailureException catch (e) {
      if (mounted) {
        showAuthSnack(
          context,
          authFailureMessage(l10n, e.failure),
          retry: () => unawaited(_send()),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AuthScaffold(
      title: l10n.authResetTitle,
      children: [
        Text(
          _sent ? l10n.authEmailSent : l10n.authResetBody,
          style: context.type.bodyL,
        ),
        const SizedBox(height: AppSpace.s16),
        ParchiInput(
          label: l10n.authEmail,
          controller: _email,
          error: _error,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          textInputAction: TextInputAction.done,
          forceLtr: true,
          onSubmitted: (_) => unawaited(_send()),
        ),
        const SizedBox(height: AppSpace.s24),
        ParchiButton(
          label: l10n.authSendResetLink,
          expand: true,
          loading: _busy,
          onPressed: () => unawaited(_send()),
        ),
      ],
    );
  }
}

class _NewPasswordForm extends ConsumerStatefulWidget {
  const _NewPasswordForm();

  @override
  ConsumerState<_NewPasswordForm> createState() => _NewPasswordFormState();
}

class _NewPasswordFormState extends ConsumerState<_NewPasswordForm> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _passwordError;
  String? _confirmError;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final email = ref.read(authRepositoryProvider).currentUser?.email;
    setState(() {
      _passwordError = passwordError(l10n, _password.text, email: email);
      _confirmError = _confirm.text == _password.text
          ? null
          : l10n.authPasswordMismatch;
    });
    if (_passwordError != null || _confirmError != null) return;
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).updatePassword(_password.text);
      ref.read(passwordRecoveryProvider.notifier).done();
      if (!mounted) return;
      showAuthSnack(context, l10n.authPasswordSaved);
      context.go(Routes.splash);
    } on AuthFailureException catch (e) {
      if (mounted) {
        setState(() => _passwordError = authFailureMessage(l10n, e.failure));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AuthScaffold(
      title: l10n.authNewPasswordTitle,
      showBack: false,
      children: [
        ParchiInput(
          label: l10n.authPassword,
          controller: _password,
          error: _passwordError,
          helper: l10n.authPasswordHelper,
          obscureText: true,
          autofillHints: const [AutofillHints.newPassword],
        ),
        const SizedBox(height: AppSpace.s16),
        ParchiInput(
          label: l10n.authConfirmPassword,
          controller: _confirm,
          error: _confirmError,
          obscureText: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => unawaited(_save()),
        ),
        const SizedBox(height: AppSpace.s24),
        ParchiButton(
          label: l10n.authSavePassword,
          expand: true,
          loading: _busy,
          onPressed: () => unawaited(_save()),
        ),
      ],
    );
  }
}
