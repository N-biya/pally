import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/brand_colors.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Outlined button with a WhatsApp-green icon only, never a green fill
/// (FE §3.7). Label defaults to "Send on WhatsApp".
class WhatsAppButton extends StatelessWidget {
  const WhatsAppButton({
    required this.onPressed,
    super.key,
    this.label,
    this.loading = false,
    this.expand = false,
  });

  final VoidCallback? onPressed;
  final String? label;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return ParchiButton(
      label: label ?? context.l10n.sendOnWhatsApp,
      onPressed: onPressed,
      variant: ParchiButtonVariant.secondary,
      loading: loading,
      expand: expand,
      icon: Icon(
        PhosphorIconsRegular.whatsappLogo,
        color: BrandColors.whatsApp(Theme.of(context).brightness),
      ),
    );
  }
}
