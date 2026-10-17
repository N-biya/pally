import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Bottom sheet for deletes (FE §3.7). The destructive button needs a
/// second tap; resolves to true only when confirmed.
class ConfirmDestructiveSheet extends StatefulWidget {
  const ConfirmDestructiveSheet({
    required this.title,
    required this.message,
    super.key,
    this.confirmLabel,
  });

  final String title;
  final String message;

  /// Defaults to "Delete".
  final String? confirmLabel;

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    String? confirmLabel,
  }) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      builder: (_) => ConfirmDestructiveSheet(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
      ),
    );
    return confirmed ?? false;
  }

  @override
  State<ConfirmDestructiveSheet> createState() =>
      _ConfirmDestructiveSheetState();
}

class _ConfirmDestructiveSheetState extends State<ConfirmDestructiveSheet> {
  bool _armed = false;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final l10n = context.l10n;
    final label = _armed
        ? l10n.tapAgainToConfirm
        : widget.confirmLabel ?? l10n.delete;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(AppSpace.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: type.titleM),
            const SizedBox(height: AppSpace.s8),
            Text(widget.message, style: type.bodyL),
            const SizedBox(height: AppSpace.s24),
            ParchiButton(
              label: label,
              variant: ParchiButtonVariant.danger,
              expand: true,
              icon: const Icon(PhosphorIconsRegular.trash),
              onPressed: () => _armed
                  ? Navigator.of(context).pop(true)
                  : setState(() => _armed = true),
            ),
            const SizedBox(height: AppSpace.s8),
            ParchiButton(
              label: l10n.cancel,
              variant: ParchiButtonVariant.text,
              expand: true,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    );
  }
}
