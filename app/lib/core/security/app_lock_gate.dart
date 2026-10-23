import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/security/app_lock.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/paper_background.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Covers the whole app while [appLockProvider] is locked (SET-05). Sits in
/// `MaterialApp.builder`, above the router, so no route can peek through.
class AppLockGate extends ConsumerWidget {
  const AppLockGate({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(windowSecureProvider);
    final locked = ref.watch(appLockProvider);
    return Stack(
      children: [
        // Kept mounted so drafts and scroll positions survive a lock, but
        // hidden from TalkBack and taps.
        ExcludeSemantics(
          excluding: locked,
          child: IgnorePointer(ignoring: locked, child: child),
        ),
        if (locked) const Positioned.fill(child: _LockScreen()),
      ],
    );
  }
}

class _LockScreen extends ConsumerStatefulWidget {
  const _LockScreen();

  @override
  ConsumerState<_LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<_LockScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Ask straight away; the button is for a cancelled prompt.
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_unlock()));
  }

  Future<void> _unlock() async {
    if (_busy || !mounted) return;
    setState(() => _busy = true);
    await ref.read(appLockProvider.notifier).unlock(context.l10n.lockReason);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    return Material(
      color: t.paper,
      child: PaperBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsetsDirectional.all(AppSpace.s24),
            child: Column(
              children: [
                const Spacer(flex: 2),
                Icon(PhosphorIconsRegular.lockKey, size: 56, color: t.brand),
                const SizedBox(height: AppSpace.s16),
                Text(
                  l10n.lockTitle,
                  style: context.type.titleL,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpace.s8),
                Text(
                  l10n.lockBody,
                  style: context.type.bodyM.copyWith(color: t.inkMuted),
                  textAlign: TextAlign.center,
                ),
                const Spacer(flex: 3),
                // Thumb zone (FE §1).
                ParchiButton(
                  label: l10n.lockUnlock,
                  icon: const Icon(PhosphorIconsRegular.fingerprint),
                  loading: _busy,
                  expand: true,
                  onPressed: () => unawaited(_unlock()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
