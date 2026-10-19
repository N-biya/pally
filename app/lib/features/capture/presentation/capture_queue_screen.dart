import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/empty_state.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Open drafts, live (newest first).
final StreamProvider<List<CaptureDraftRow>> openDraftsProvider =
    StreamProvider.autoDispose<List<CaptureDraftRow>>(
      (ref) => ref.watch(captureDraftRepositoryProvider).watchOpen(),
    );

/// `/capture/queue` (CAP-06, FE §5.9): drafts with status chips; tap to
/// review, swipe to discard (deletes the cached voice note / picture).
class CaptureQueueScreen extends ConsumerWidget {
  const CaptureQueueScreen({super.key});

  Future<bool> _discard(
    BuildContext context,
    WidgetRef ref,
    CaptureDraftRow d,
  ) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ConfirmDestructiveSheet.show(
      context,
      title: l10n.reviewDiscardTitle,
      message: l10n.reviewDiscardBody,
      confirmLabel: l10n.reviewDiscard,
    );
    if (!ok) return false;
    await ref
        .read(captureDraftRepositoryProvider)
        .close(d.id, CaptureDraftStatus.discarded);
    messenger.showSnackBar(SnackBar(content: Text(l10n.queueDiscarded)));
    return true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.queueTitle)),
      body: switch (ref.watch(openDraftsProvider)) {
        AsyncData(value: final drafts) when drafts.isEmpty => Center(
          child: SingleChildScrollView(
            child: EmptyState(
              illustration: const AppIllustration(Illustration.queuedCapture),
              headline: l10n.queueEmptyTitle,
              message: l10n.queueEmptyBody,
            ),
          ),
        ),
        AsyncData(value: final drafts) => ListView.separated(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          itemCount: drafts.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpace.s8),
          itemBuilder: (context, i) {
            final d = drafts[i];
            return Dismissible(
              key: ValueKey(d.id),
              direction: DismissDirection.endToStart,
              confirmDismiss: (_) => _discard(context, ref, d),
              background: Container(
                alignment: AlignmentDirectional.centerEnd,
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpace.s24,
                ),
                decoration: BoxDecoration(
                  color: context.tokens.dangerSoft,
                  borderRadius: BorderRadius.circular(AppRadius.slip),
                ),
                child: Icon(
                  PhosphorIconsRegular.trash,
                  color: context.tokens.danger,
                ),
              ),
              child: _DraftTile(
                draft: d,
                onTap: () =>
                    unawaited(context.push(Routes.captureReview(d.id))),
              ),
            );
          },
        ),
        AsyncError() => Center(child: Text(l10n.authErrUnknown)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _DraftTile extends StatelessWidget {
  const _DraftTile({required this.draft, required this.onTap});

  final CaptureDraftRow draft;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    final d = draft;
    final (IconData icon, String title) = switch (d.inputType) {
      CaptureInputType.audio => (
        PhosphorIconsRegular.microphone,
        l10n.queueVoice,
      ),
      CaptureInputType.image => (PhosphorIconsRegular.image, l10n.queuePicture),
      CaptureInputType.text => (
        PhosphorIconsRegular.chatText,
        (d.body ?? '').trim().split('\n').first,
      ),
    };
    final (String chip, Color color) = switch (d.status) {
      CaptureDraftStatus.parsing => (l10n.queueParsing, t.info),
      CaptureDraftStatus.readyForReview => (l10n.queueReady, t.success),
      CaptureDraftStatus.failed => (l10n.queueFailed, t.danger),
      _ => (l10n.queueQueued, t.inkMuted),
    };
    return Material(
      color: t.paperRaised,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: t.rule),
        borderRadius: BorderRadius.circular(AppRadius.slip),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon),
        title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${relativeDayLabel(d.createdAt, l10n)} · '
          '${formatTime(d.createdAt, l10n.localeName)}',
          style: context.type.caption,
        ),
        trailing: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.s8,
            vertical: AppSpace.s4,
          ),
          decoration: BoxDecoration(
            border: Border.all(color: color),
            borderRadius: BorderRadius.circular(AppRadius.chip),
          ),
          child: Text(
            chip,
            style: context.type.caption.copyWith(color: color),
          ),
        ),
      ),
    );
  }
}
