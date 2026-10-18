import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/features/auth/data/auth_repository.dart';
import 'package:parchi/features/auth/domain/auth_failure.dart';
import 'package:parchi/features/auth/presentation/auth_messages.dart';
import 'package:parchi/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:url_launcher/url_launcher.dart';

/// "Check your email" (FE §5.2): open the mail app, or resend with a 60 s
/// cooldown (matches the server's `max_frequency`).
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({required this.email, super.key});

  final String email;

  static const cooldown = Duration(seconds: 60);

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  Timer? _timer;
  // Sign-up just sent an email, so start in cooldown.
  int _secondsLeft = VerifyEmailScreen.cooldown.inSeconds;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _secondsLeft = VerifyEmailScreen.cooldown.inSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsLeft <= 1) t.cancel();
      setState(() => _secondsLeft--);
    });
  }

  Future<void> _resend() async {
    final l10n = context.l10n;
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).resendConfirmation(widget.email);
      if (!mounted) return;
      showAuthSnack(context, l10n.authEmailSent);
      _startCooldown();
    } on AuthFailureException catch (e) {
      if (mounted) showAuthSnack(context, authFailureMessage(l10n, e.failure));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final waiting = _secondsLeft > 0;
    return AuthScaffold(
      illustration: const AppIllustration(Illustration.queuedCapture),
      title: l10n.authVerifyTitle,
      children: [
        Text(
          l10n.authVerifyBody(ltrIsolate(widget.email)),
          style: context.type.bodyL,
        ),
        const SizedBox(height: AppSpace.s24),
        ParchiButton(
          label: l10n.authOpenEmail,
          expand: true,
          // Opens the user's mail app (compose view on most phones).
          onPressed: () => unawaited(launchUrl(Uri.parse('mailto:'))),
        ),
        const SizedBox(height: AppSpace.s8),
        ParchiButton(
          label: waiting ? l10n.authResendIn(_secondsLeft) : l10n.authResend,
          variant: ParchiButtonVariant.secondary,
          expand: true,
          loading: _busy,
          onPressed: waiting ? null : () => unawaited(_resend()),
        ),
      ],
    );
  }
}
