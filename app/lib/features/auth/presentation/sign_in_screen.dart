import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/config/env.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/l10n/locale_controller.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/app_logo.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/auth/data/auth_repository.dart';
import 'package:parchi/features/auth/domain/auth_failure.dart';
import 'package:parchi/features/auth/presentation/auth_messages.dart';
import 'package:parchi/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Sign in (FE §5.2). Success needs no navigation: the auth event updates
/// the start state and the router redirect moves on.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _emailError;
  String? _passwordError;
  bool _busyEmail = false;
  bool _busyGoogle = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _google() async {
    setState(() => _busyGoogle = true);
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
    } on AuthFailureException catch (e) {
      if (mounted) _show(e.failure, retry: _google);
    } finally {
      if (mounted) setState(() => _busyGoogle = false);
    }
  }

  Future<void> _signIn() async {
    final l10n = context.l10n;
    setState(() {
      _emailError = emailError(l10n, _email.text);
      _passwordError = _password.text.isEmpty ? l10n.authPasswordShort : null;
    });
    if (_emailError != null || _passwordError != null) return;
    setState(() => _busyEmail = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .signInWithEmail(_email.text, _password.text);
    } on AuthFailureException catch (e) {
      if (!mounted) return;
      switch (e.failure) {
        case AuthFailure.invalidCredentials:
          setState(() => _passwordError = authFailureMessage(l10n, e.failure));
        case AuthFailure.emailNotConfirmed:
          context.go(Routes.verifyEmailFor(_email.text.trim()));
        case AuthFailure.cancelled ||
            AuthFailure.network ||
            AuthFailure.emailInUse ||
            AuthFailure.weakPassword ||
            AuthFailure.rateLimited ||
            AuthFailure.googleUnavailable ||
            AuthFailure.unknown:
          _show(e.failure, retry: _signIn);
      }
    } finally {
      if (mounted) setState(() => _busyEmail = false);
    }
  }

  void _show(AuthFailure f, {required Future<void> Function() retry}) =>
      showAuthSnack(
        context,
        authFailureMessage(context.l10n, f),
        retry: f == AuthFailure.network ? () => unawaited(retry()) : null,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    return AuthScaffold(
      showBack: false,
      actions: const [_LanguageToggle()],
      illustration: const AppLogo(size: 120),
      children: [
        Text(l10n.authHeadline, style: context.type.displayL),
        const SizedBox(height: AppSpace.s24),
        // Hidden until a real Google OAuth client is configured.
        if (ref.watch(googleSignInReadyProvider)) ...[
          ParchiButton(
            label: l10n.authContinueGoogle,
            variant: ParchiButtonVariant.secondary,
            expand: true,
            loading: _busyGoogle,
            icon: const Icon(PhosphorIconsRegular.googleLogo),
            onPressed: _busyEmail ? null : () => unawaited(_google()),
          ),
          const SizedBox(height: AppSpace.s16),
          Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpace.s12,
                ),
                child: Text(
                  l10n.authOr,
                  style: context.type.caption.copyWith(color: t.inkMuted),
                ),
              ),
              const Expanded(child: Divider()),
            ],
          ),
          const SizedBox(height: AppSpace.s16),
        ],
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
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => unawaited(_signIn()),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s24),
        ParchiButton(
          label: l10n.authSignIn,
          expand: true,
          loading: _busyEmail,
          onPressed: _busyGoogle ? null : () => unawaited(_signIn()),
        ),
        const SizedBox(height: AppSpace.s8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            ParchiButton(
              label: l10n.authCreateAccount,
              variant: ParchiButtonVariant.text,
              onPressed: () => context.go(Routes.signUp),
            ),
            ParchiButton(
              label: l10n.authForgotPassword,
              variant: ParchiButtonVariant.text,
              onPressed: () => context.go(Routes.resetPassword),
            ),
          ],
        ),
      ],
    );
  }
}

/// EN | اردو at the top so Urdu users can switch before signing in.
class _LanguageToggle extends ConsumerWidget {
  const _LanguageToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final urdu = Localizations.localeOf(context).languageCode == 'ur';
    return ParchiButton(
      label: urdu ? l10n.languageEnglish : l10n.languageUrdu,
      variant: ParchiButtonVariant.text,
      onPressed: () => unawaited(
        ref
            .read(localeControllerProvider.notifier)
            .set(urdu ? AppLanguage.english : AppLanguage.urdu),
      ),
    );
  }
}
