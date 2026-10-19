import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/router/routes.dart';
import 'package:parchi/core/settings/ai_settings.dart';
import 'package:parchi/core/widgets/app_illustration.dart';
import 'package:parchi/core/widgets/confirm_destructive_sheet.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/features/capture/application/draft_processor.dart';
import 'package:parchi/features/capture/application/review_seed.dart';
import 'package:parchi/features/capture/data/capture_draft_repository.dart';
import 'package:parchi/features/capture/domain/preprocess.dart';
import 'package:parchi/features/capture/presentation/widgets/review_form.dart';
import 'package:parchi/features/capture/presentation/widgets/review_states.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

enum _Menu { reRead, manual, discard }

/// `/capture/review/:draftId` (CAP-04, FE §5.8): follows the draft through
/// reading, queued, failed, not-an-order and ready, with a manual
/// fallback at every step.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({required this.draftId, super.key});

  final String draftId;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  bool _manual = false;
  bool _anyway = false;

  CaptureDraftRepository get _drafts =>
      ref.read(captureDraftRepositoryProvider);

  Future<void> _reRead() async {
    setState(() {
      _manual = false;
      _anyway = false;
    });
    await _drafts.setStatus(widget.draftId, CaptureDraftStatus.queued);
    // The queue runner picks it up from the status change.
    ref.invalidate(reviewSeedProvider(widget.draftId));
  }

  Future<void> _discard() async {
    final l10n = context.l10n;
    final ok = await ConfirmDestructiveSheet.show(
      context,
      title: l10n.reviewDiscardTitle,
      message: l10n.reviewDiscardBody,
      confirmLabel: l10n.reviewDiscard,
    );
    if (!ok || !mounted) return;
    await _drafts.close(widget.draftId, CaptureDraftStatus.discarded);
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.today);
    }
  }

  void _menu(_Menu m) => switch (m) {
    _Menu.reRead => unawaited(_reRead()),
    _Menu.manual => setState(() => _manual = true),
    _Menu.discard => unawaited(_discard()),
  };

  Widget _menuButton({bool canReRead = true}) {
    final l10n = context.l10n;
    return PopupMenuButton<_Menu>(
      tooltip: l10n.orderMore,
      icon: const Icon(PhosphorIconsRegular.dotsThreeVertical),
      onSelected: _menu,
      itemBuilder: (_) => [
        if (canReRead)
          PopupMenuItem(value: _Menu.reRead, child: Text(l10n.reviewReRead)),
        PopupMenuItem(
          value: _Menu.manual,
          child: Text(l10n.reviewFillManually),
        ),
        PopupMenuItem(value: _Menu.discard, child: Text(l10n.reviewDiscard)),
      ],
    );
  }

  Scaffold _page(Widget body) => Scaffold(
    appBar: AppBar(
      title: Text(context.l10n.reviewTitle),
      actions: [_menuButton()],
    ),
    body: body,
  );

  Widget _manualButton() => ParchiButton(
    label: context.l10n.reviewFillManuallyInstead,
    variant: ParchiButtonVariant.text,
    onPressed: () => setState(() => _manual = true),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final draft = ref.watch(captureDraftProvider(widget.draftId));
    final aiOn = ref.watch(aiReadingEnabledProvider);
    return switch (draft) {
      AsyncData(value: final CaptureDraftRow d)
          when d.status != CaptureDraftStatus.saved &&
              d.status != CaptureDraftStatus.discarded =>
        _forDraft(d, aiOn),
      AsyncData() || AsyncError() => _page(
        Center(child: Text(l10n.reviewGone)),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }

  Widget _forDraft(CaptureDraftRow d, bool aiOn) {
    final l10n = context.l10n;
    final truncated = d.body != null && preprocess(d.body!).truncated;
    if (d.inputType == CaptureInputType.image) {
      // Payment screenshots go to the payment flow (PAY-04).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.pushReplacement(Routes.newPaymentFromImage(d.imagePath!));
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_manual || !aiOn) {
      return ReviewForm(
        key: const ValueKey('manual'),
        draft: d,
        seed: null,
        menu: _menuButton(canReRead: aiOn),
      );
    }
    switch (d.status) {
      case CaptureDraftStatus.parsing:
        return _page(
          ReviewReading(onManual: () => setState(() => _manual = true)),
        );
      case CaptureDraftStatus.queued:
        return _page(
          ReviewMessage(
            illustration: Illustration.queuedCapture,
            headline: l10n.reviewQueuedTitle,
            message: l10n.reviewQueuedBody,
            primary: _manualButton(),
          ),
        );
      case CaptureDraftStatus.failed:
        return _page(
          ReviewMessage(
            headline: draftErrorMessage(d.error, l10n),
            message: '',
            primary: ParchiButton(
              label: l10n.reviewTryAgain,
              icon: const Icon(PhosphorIconsRegular.arrowClockwise),
              onPressed: () => unawaited(_reRead()),
            ),
            secondary: _manualButton(),
          ),
        );
      case CaptureDraftStatus.readyForReview:
        return switch (ref.watch(reviewSeedProvider(d.id))) {
          AsyncData(value: final seed?) when !seed.hints.isOrder && !_anyway =>
            _page(
              ReviewMessage(
                headline: l10n.reviewNotOrderTitle,
                message: d.body ?? seed.hints.transcript ?? '',
                primary: ParchiButton(
                  label: l10n.reviewCreateAnyway,
                  onPressed: () => setState(() => _anyway = true),
                ),
                secondary: ParchiButton(
                  label: l10n.reviewDiscard,
                  variant: ParchiButtonVariant.text,
                  onPressed: () => unawaited(_discard()),
                ),
              ),
            ),
          AsyncData(value: final seed?) => ReviewForm(
            key: const ValueKey('ai'),
            draft: d,
            seed: seed,
            menu: _menuButton(),
            truncated: truncated,
          ),
          AsyncData() || AsyncError() => _page(
            ReviewMessage(
              headline: l10n.draftErrRead,
              message: '',
              primary: _manualButton(),
            ),
          ),
          _ => _page(
            ReviewReading(onManual: () => setState(() => _manual = true)),
          ),
        };
      case CaptureDraftStatus.saved || CaptureDraftStatus.discarded:
        return _page(Center(child: Text(l10n.reviewGone)));
    }
  }
}
