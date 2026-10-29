import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/painters.dart';
import 'package:parchi/core/widgets/qr_code.dart';
import 'package:parchi/features/catalog/application/menu_card.dart';

/// The shareable menu card (GROW-01, FE §12.5): paper, business name,
/// products with prices in mono, and a QR to the order page when the page
/// is set up. Language follows the surrounding Localizations and theme.
class MenuCard extends StatelessWidget {
  const MenuCard({
    required this.businessName,
    required this.lines,
    this.pageUrl,
    super.key,
  });

  final String businessName;
  final List<MenuCardLine> lines;
  final String? pageUrl;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final l10n = context.l10n;
    final rule = PaintedStrip(painter: DashedRulePainter(t.rule), height: 9);
    return Container(
      color: t.paperRaised,
      padding: const EdgeInsetsDirectional.all(AppSpace.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(businessName, style: type.titleL, textAlign: TextAlign.center),
          const SizedBox(height: AppSpace.s4),
          Text(
            l10n.menuCardTitle,
            style: type.label.copyWith(color: t.inkMuted),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpace.s12),
          rule,
          const SizedBox(height: AppSpace.s8),
          if (lines.isEmpty)
            Text(
              l10n.menuCardEmpty,
              style: type.bodyM.copyWith(color: t.inkMuted),
              textAlign: TextAlign.center,
            ),
          for (final line in lines)
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                vertical: AppSpace.s4,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Text(line.name, style: type.bodyL)),
                  const SizedBox(width: AppSpace.s12),
                  Ltr(child: Text(line.price, style: type.numM)),
                ],
              ),
            ),
          const SizedBox(height: AppSpace.s8),
          rule,
          if (pageUrl case final url?) ...[
            const SizedBox(height: AppSpace.s16),
            Center(child: QrCodeView(data: url, size: 160)),
            const SizedBox(height: AppSpace.s8),
            Text(
              l10n.menuCardScan,
              style: type.bodyM,
              textAlign: TextAlign.center,
            ),
            Ltr(
              child: Text(
                url,
                style: type.numS.copyWith(color: t.inkMuted),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
