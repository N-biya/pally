import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/auth/data/auth_repository.dart';
import 'package:parchi/features/auth/domain/auth_failure.dart';
import 'package:parchi/features/auth/presentation/auth_messages.dart';
import 'package:parchi/features/auth/presentation/widgets/auth_scaffold.dart';

/// Email sign-up (AUTH-03): validates locally, then Supabase emails a
/// confirmation link and we move to the verify-email screen.
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _emailError;
  String? _passwordError;
  String? _confirmError;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    setState(() {
      _emailError = emailError(l10n, _email.text);
      _passwordError = passwordError(l10n, _password.text, email: _email.text);
      _confirmError = _confirm.text == _password.text
          ? null
          : l10n.authPasswordMismatch;
    });
    if (_emailError != null ||
        _passwordError != null ||
        _confirmError != null) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .signUpWithEmail(_email.text, _password.text);
      if (mounted) context.go(Routes.verifyEmailFor(_email.text.trim()));
    } on AuthFailureException catch (e) {
      if (!mounted) return;
      if (e.failure == AuthFailure.emailInUse) {
        setState(() => _emailError = authFailureMessage(l10n, e.failure));
      } else if (e.failure == AuthFailure.weakPassword) {
        setState(() => _passwordError = authFailureMessage(l10n, e.failure));
      } else {
        showAuthSnack(
          context,
          authFailureMessage(l10n, e.failure),
          retry: () => unawaited(_submit()),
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
      title: l10n.authSignUpTitle,
      children: [
        AutofillGroup(
          child: Column(
            children: [
              ParchiInput(
                label: l10n.authEmail,
                controller: _email,
                error: _emailError,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                forceLtr: true,
              ),
              const SizedBox(height: AppSpace.s16),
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
                onSubmitted: (_) => unawaited(_submit()),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s24),
        ParchiButton(
          label: l10n.authSignUp,
          expand: true,
          loading: _busy,
          onPressed: () => unawaited(_submit()),
        ),
        const SizedBox(height: AppSpace.s8),
        ParchiButton(
          label: l10n.authHaveAccount,
          variant: ParchiButtonVariant.text,
          expand: true,
          onPressed: () => context.go(Routes.signIn),
        ),
      ],
    );
  }
}
