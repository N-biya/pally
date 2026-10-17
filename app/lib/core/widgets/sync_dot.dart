import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Cloud sync state shown by [SyncDot].
sealed class SyncState {
  const SyncState();
}

class Synced extends SyncState {
  const Synced();
}

class Syncing extends SyncState {
  const Syncing();
}

class SyncPending extends SyncState {
  const SyncPending(this.count);
  final int count;
}

class SyncFailed extends SyncState {
  const SyncFailed();
}

/// Tiny app-bar indicator (FE §3.7). Each state has its own icon and a
/// spoken/tooltip label, so it is never colour alone.
class SyncDot extends StatelessWidget {
  const SyncDot(this.state, {super.key});

  final SyncState state;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final (icon, color, label) = switch (state) {
      Synced() => (PhosphorIconsRegular.cloudCheck, t.success, l10n.syncSynced),
      Syncing() => (
        PhosphorIconsRegular.arrowsClockwise,
        t.info,
        l10n.syncSyncing,
      ),
      SyncPending(:final count) => (
        PhosphorIconsRegular.cloudArrowUp,
        t.warning,
        l10n.syncPending(count),
      ),
      SyncFailed() => (
        PhosphorIconsRegular.cloudWarning,
        t.danger,
        l10n.syncError,
      ),
    };
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: ExcludeSemantics(child: Icon(icon, size: 20, color: color)),
          ),
        ),
      ),
    );
  }
}
