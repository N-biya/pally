import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/business.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/utils/contact_launcher.dart';
import 'package:parchi/core/utils/share.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/core/widgets/qr_code.dart';
import 'package:parchi/features/order_page/data/order_page_service.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Link name with a live availability check, then the full link with
/// Share, QR and "See what customers see" (FE §12.1).
class OrderPageLink extends ConsumerStatefulWidget {
  const OrderPageLink({required this.business, super.key});

  final Business business;

  @override
  ConsumerState<OrderPageLink> createState() => _OrderPageLinkState();
}

class _OrderPageLinkState extends ConsumerState<OrderPageLink> {
  late final _slug = TextEditingController(
    text: widget.business.publicSlug ?? suggestSlug(widget.business.name),
  );
  Timer? _debounce;
  String? _problem;
  bool _checking = false;
  bool _saving = false;

  String get _value => _slug.text.trim().toLowerCase();
  bool get _unchanged => _value == widget.business.publicSlug;

  @override
  void dispose() {
    _debounce?.cancel();
    _slug.dispose();
    super.dispose();
  }

  void _changed(String _) {
    _debounce?.cancel();
    final local = slugFormatProblem(_value);
    setState(() {
      _problem = local;
      _checking = local == null && !_unchanged;
    });
    if (local != null || _unchanged) return;
    _debounce = Timer(const Duration(milliseconds: 600), () async {
      final value = _value;
      String? problem;
      try {
        problem = await ref.read(orderPageServiceProvider).check(value);
      } on Exception {
        problem = 'offline';
      }
      if (!mounted || value != _value) return;
      setState(() {
        _problem = problem;
        _checking = false;
      });
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    String? problem;
    try {
      problem = await ref.read(orderPageServiceProvider).save(_value);
      if (problem == null) {
        await ref
            .read(businessRepositoryProvider)
            .update(widget.business.copyWith(publicSlug: _value));
      }
    } on Exception {
      problem = 'offline';
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _problem = problem;
    });
  }

  String? _message(AppLocalizations l10n) => switch (_problem) {
    null => null,
    'reserved' => l10n.pageSlugReserved,
    'taken' => l10n.pageSlugTaken,
    'rate_limited' => l10n.pageSlugTooMany,
    'offline' => l10n.pageSlugOffline,
    _ => l10n.pageSlugInvalid,
  };

  void _showQr(String url) => unawaited(
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.business.name, style: context.type.titleL),
              const SizedBox(height: AppSpace.s16),
              QrCodeView(data: url),
              const SizedBox(height: AppSpace.s12),
              Ltr(child: Text(url, style: context.type.numM)),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final saved = widget.business.publicSlug;
    final canSave = !_unchanged && _problem == null && !_checking && !_saving;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ParchiInput(
          label: l10n.pageSlug,
          controller: _slug,
          prefixText: '$orderPageBaseUrl/',
          forceLtr: true,
          helper: _checking
              ? l10n.pageSlugChecking
              : (!_unchanged && _problem == null ? l10n.pageSlugFree : null),
          error: _message(l10n),
          onChanged: _changed,
        ),
        if (!_unchanged) ...[
          const SizedBox(height: AppSpace.s8),
          ParchiButton(
            label: l10n.pageSlugSave,
            loading: _saving,
            onPressed: canSave ? () => unawaited(_save()) : null,
          ),
        ],
        if (saved != null) ...[
          const SizedBox(height: AppSpace.s12),
          Ltr(
            child: SelectableText(
              orderPageUrl(saved),
              style: context.type.numM,
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: [
              ParchiButton(
                label: l10n.pageShareLink,
                variant: ParchiButtonVariant.secondary,
                icon: const Icon(PhosphorIconsRegular.shareNetwork),
                onPressed: () => unawaited(
                  ref.read(sharerProvider)(text: orderPageUrl(saved)),
                ),
              ),
              ParchiButton(
                label: l10n.pageShowQr,
                variant: ParchiButtonVariant.secondary,
                icon: const Icon(PhosphorIconsRegular.qrCode),
                onPressed: () => _showQr(orderPageUrl(saved)),
              ),
              ParchiButton(
                label: l10n.pagePreview,
                variant: ParchiButtonVariant.text,
                onPressed: () => unawaited(
                  ref
                      .read(contactLauncherProvider)
                      .openUrl(orderPageUrl(saved)),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
