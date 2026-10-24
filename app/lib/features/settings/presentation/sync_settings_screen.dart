import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/db_providers.dart';
import 'package:parchi/core/db/outbox_dao.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/sync/sync_controller.dart';
import 'package:parchi/core/sync/sync_status.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/section_header.dart';
import 'package:parchi/core/widgets/sync_dot.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// The name a seller understands for a synced table.
String syncTableLabel(String table, AppLocalizations l10n) => switch (table) {
  'businesses' => l10n.syncTableBusiness,
  'products' => l10n.syncTableProduct,
  'product_variants' => l10n.syncTableVariant,
  'customers' => l10n.syncTableCustomer,
  'customer_addresses' => l10n.syncTableAddress,
  'orders' => l10n.syncTableOrder,
  'order_items' => l10n.syncTableOrderItem,
  'payments' => l10n.syncTablePayment,
  'message_templates' => l10n.syncTableTemplate,
  _ => l10n.syncTableMessage,
};

/// Settings → Sync (SYNC-03, FE §5.18): last synced, changes waiting,
/// changes the server refused (with retry), and "Sync now".
class SyncSettingsScreen extends ConsumerWidget {
  const SyncSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final t = context.tokens;
    final type = context.type;
    final run = ref.watch(syncControllerProvider);
    final counts =
        ref.watch(outboxCountsProvider).value ?? (pending: 0, failed: 0);
    final failed = ref.watch(failedSyncEntriesProvider).value ?? const [];

    final last = run.lastSyncedAt;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.syncTitle)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        children: [
          Row(
            children: [
              SyncDot(ref.watch(syncStateProvider)),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  last == null
                      ? l10n.syncNever
                      : l10n.syncLastSynced(
                          '${relativeDayLabel(last, l10n)}, '
                          '${formatTime(last, l10n.localeName)}',
                        ),
                  style: type.bodyL,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s8),
          Text(
            counts.pending > 0
                ? l10n.syncPending(counts.pending)
                : l10n.syncAllBackedUp,
            style: type.bodyM.copyWith(color: t.inkMuted),
          ),
          if (run.lastFailed && !run.running) ...[
            const SizedBox(height: AppSpace.s8),
            Text(
              l10n.syncLastFailed,
              style: type.bodyM.copyWith(color: t.warning),
            ),
          ],
          const SizedBox(height: AppSpace.s16),
          FilledButton.icon(
            onPressed: run.running
                ? null
                : () => unawaited(ref.read(syncNowProvider)()),
            icon: run.running
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(PhosphorIconsRegular.arrowsClockwise),
            label: Text(run.running ? l10n.syncRunning : l10n.syncNow),
          ),
          if (failed.isNotEmpty) ...[
            const SizedBox(height: AppSpace.s24),
            SectionHeader(l10n.syncFailedTitle(failed.length)),
            Text(
              l10n.syncFailedBody,
              style: type.bodyM.copyWith(color: t.inkMuted),
            ),
            const SizedBox(height: AppSpace.s8),
            for (final e in failed) _FailedTile(entry: e),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: () async {
                  await _retry(ref, failed.map((e) => e.id));
                },
                child: Text(l10n.syncRetryAll),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Puts rejected entries back in the push queue and syncs.
Future<void> _retry(WidgetRef ref, Iterable<int> ids) async {
  await OutboxDao(ref.read(appDatabaseProvider)).retry(ids);
  unawaited(ref.read(syncNowProvider)());
}

class _FailedTile extends ConsumerWidget {
  const _FailedTile({required this.entry});

  final OutboxEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    // PSEC-01: another phone already saved this transaction ID; the server's
    // unique index refused it, so retrying can never work.
    final duplicateRef =
        entry.targetTable == 'payments' && entry.lastError == '23505';
    return ListTile(
      contentPadding: EdgeInsetsDirectional.zero,
      leading: Icon(
        PhosphorIconsRegular.warningCircle,
        color: context.tokens.danger,
      ),
      title: Text(syncTableLabel(entry.targetTable, l10n)),
      subtitle: Text(
        '${relativeDayLabel(entry.createdAt, l10n)} · '
        '${duplicateRef ? l10n.syncDuplicatePaymentRef : l10n.syncErrorCode(entry.lastError ?? '?')}',
      ),
      trailing: duplicateRef
          ? null
          : TextButton(
              onPressed: () => unawaited(_retry(ref, [entry.id])),
              child: Text(l10n.syncRetry),
            ),
    );
  }
}
