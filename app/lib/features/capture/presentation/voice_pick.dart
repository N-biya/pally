import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/features/capture/application/share_intake.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/data/intake_channel.dart';
import 'package:parchi/features/capture/presentation/record_voice_sheet.dart';

/// "Record voice order" in the capture sheet (CAP-05): record in the app,
/// then the same checks as a shared voice note, then review. The sheet
/// can switch to picking a saved file instead.
Future<void> recordVoiceNote(BuildContext context, WidgetRef ref) async {
  final result = await RecordVoiceSheet.show(context);
  if (result == null || !context.mounted) return;
  if (result.pickFile) return pickVoiceNote(context, ref);
  final file = result.file;
  if (file != null) await _openVoiceNote(context, ref, file);
}

/// The system audio picker, then the same checks as a shared voice note,
/// then review.
Future<void> pickVoiceNote(BuildContext context, WidgetRef ref) async {
  final picked = await ref.read(intakeChannelProvider).pickAudio();
  if (picked == null || !context.mounted) return;
  await _openVoiceNote(context, ref, picked);
}

Future<void> _openVoiceNote(
  BuildContext context,
  WidgetRef ref,
  SharedFile file,
) async {
  final outcome = await ShareIntakeService(
    ref.read(captureDraftRepositoryProvider),
  ).handlePicked(file);
  if (!context.mounted) return;
  if (outcome.rejected > 0) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.intakeRejected(outcome.rejected))),
    );
  }
  final route = routeFor(outcome);
  if (route != null) await context.push(route);
}
