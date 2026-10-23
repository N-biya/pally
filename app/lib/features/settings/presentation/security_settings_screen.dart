import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/security/app_lock.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';

/// `/settings/security` (SET-05, PRD SET-6, SEC §7): app lock and screen
/// privacy. Both are device-local.
class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  ConsumerState<SecuritySettingsScreen> createState() =>
      _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState
    extends ConsumerState<SecuritySettingsScreen> {
  bool _busy = false;

  /// Turning the lock on needs a working screen lock and one successful
  /// check, so the seller can't lock themselves out. Turning it off also
  /// asks, so someone holding an unlocked phone can't just switch it off.
  Future<void> _toggleLock(bool on) async {
    final l10n = context.l10n;
    final auth = ref.read(deviceAuthProvider);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      if (on && !await auth.isAvailable()) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.lockUnavailable)));
        return;
      }
      if (!await auth.authenticate(l10n.lockReason)) return;
      await ref.read(securitySettingsProvider.notifier).setAppLock(on: on);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = ref.watch(securitySettingsProvider);
    final muted = context.type.bodyM.copyWith(color: context.tokens.inkMuted);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsSecurity)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          SwitchListTile(
            contentPadding: EdgeInsetsDirectional.zero,
            title: Text(l10n.securityAppLock, style: context.type.label),
            subtitle: Text(l10n.securityAppLockNote, style: muted),
            value: s.appLock,
            onChanged: _busy ? null : (v) => unawaited(_toggleLock(v)),
          ),
          const Divider(),
          SwitchListTile(
            contentPadding: EdgeInsetsDirectional.zero,
            title: Text(l10n.securityScreenPrivacy, style: context.type.label),
            subtitle: Text(l10n.securityScreenPrivacyNote, style: muted),
            value: s.screenPrivacy,
            onChanged: (v) => unawaited(
              ref
                  .read(securitySettingsProvider.notifier)
                  .setScreenPrivacy(on: v),
            ),
          ),
        ],
      ),
    );
  }
}
