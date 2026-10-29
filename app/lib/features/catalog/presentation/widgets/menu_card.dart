import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/painters.dart';
import 'package:parchi/core/widgets/qr_code.dart';
import 'package:parchi/features/catalog/application/menu_card.dart';

/// The shareable menu card (GROW-01, FE §12.5): a brand band with the
/// business name, an optional headline stamp, products with dotted leaders
/// to mono prices, a QR to the order page when it's on, and the seller's
/// stickers on top. Colours, language and fonts follow the surrounding
/// theme and Localizations.
///
/// With [onStickerMoved] / [onStickerRemoved] the stickers can be dragged
/// and tapped away (the preview); without them they are fixed (the share).
class MenuCard extends StatelessWidget {
  const MenuCard({
    required this.businessName,
    required this.lines,
    this.pageUrl,
    this.headline,
    this.stickers = const [],
    this.onStickerMoved,
    this.onStickerRemoved,
    super.key,
  });

  final String businessName;
  final List<MenuCardLine> lines;
  final String? pageUrl;
  final String? headline;
  final List<MenuSticker> stickers;
  final void Function(int index, double x, double y)? onStickerMoved;
  final void Function(int index)? onStickerRemoved;

  static const _stickerSize = 44.0;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ColoredBox(
      color: t.paperRaised,
      child: Stack(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Band(name: businessName),
              PaintedStrip(painter: PerforationPainter(t.brand), height: 10),
              _Body(lines: lines, headline: headline, pageUrl: pageUrl),
            ],
          ),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                children: [
                  for (var i = 0; i < stickers.length; i++)
                    _sticker(i, box.biggest),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sticker(int i, Size size) {
    final s = stickers[i];
    final glyph = Text(
      s.emoji,
      style: const TextStyle(fontSize: _stickerSize * .8, height: 1),
    );
    final moved = onStickerMoved;
    // Absolute, not directional: a sticker is a spot on the picture and
    // must stay under the finger that drags it in either language.
    return Positioned(
      left: s.x * (size.width - _stickerSize),
      top: s.y * (size.height - _stickerSize),
      width: _stickerSize,
      height: _stickerSize,
      child: moved == null
          ? Center(child: glyph)
          : GestureDetector(
              onTap: () => onStickerRemoved?.call(i),
              onPanUpdate: (d) => moved(
                i,
                (s.x + d.delta.dx / (size.width - _stickerSize)).clamp(0, 1),
                (s.y + d.delta.dy / (size.height - _stickerSize)).clamp(0, 1),
              ),
              child: Center(child: glyph),
            ),
    );
  }
}

class _Band extends StatelessWidget {
  const _Band({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final on = t.onBrand;
    return ColoredBox(
      color: t.brand,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpace.s24,
          AppSpace.s32,
          AppSpace.s24,
          AppSpace.s24,
        ),
        child: Column(
          children: [
            Text(
              name,
              textAlign: TextAlign.center,
              style: type.displayL.copyWith(color: on, fontSize: 32),
            ),
            const SizedBox(height: AppSpace.s8),
            Text(
              type.uppercaseStamps
                  ? context.l10n.menuCardTitle.toUpperCase()
                  : context.l10n.menuCardTitle,
              style: type.label.copyWith(
                color: on.withValues(alpha: .85),
                letterSpacing: type.uppercaseStamps ? 4 : 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.lines, this.headline, this.pageUrl});

  final List<MenuCardLine> lines;
  final String? headline;
  final String? pageUrl;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final l10n = context.l10n;
    final title = headline?.trim() ?? '';
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.s24,
        AppSpace.s16,
        AppSpace.s24,
        AppSpace.s24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title.isNotEmpty) ...[
            Center(
              child: Transform.rotate(
                angle: -.03,
                child: Container(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpace.s16,
                    vertical: AppSpace.s4,
                  ),
                  decoration: BoxDecoration(
                    color: t.stamp,
                    borderRadius: BorderRadius.circular(AppRadius.slip),
                  ),
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: type.titleM.copyWith(color: t.onStamp),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.s16),
          ],
          if (lines.isEmpty)
            Text(
              l10n.menuCardEmpty,
              style: type.bodyM.copyWith(color: t.inkMuted),
              textAlign: TextAlign.center,
            ),
          for (final line in lines)
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                vertical: AppSpace.s8,
              ),
              child: LayoutBuilder(
                builder: (context, box) => Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: box.maxWidth * .56,
                      ),
                      child: Text(line.name, style: type.titleM),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSpace.s4,
                        ),
                        child: PaintedStrip(
                          painter: DottedLeaderPainter(t.inkFaint),
                          height: 14,
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: box.maxWidth * .4,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Ltr(
                          child: Text(
                            line.price,
                            style: type.numM.copyWith(color: t.ink),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (pageUrl case final url?) ...[
            const SizedBox(height: AppSpace.s16),
            CustomPaint(
              painter: DashedRRectPainter(t.brand),
              child: Padding(
                padding: const EdgeInsetsDirectional.all(AppSpace.s12),
                child: Row(
                  children: [
                    QrCodeView(data: url, size: 104),
                    const SizedBox(width: AppSpace.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l10n.menuCardScan, style: type.titleM),
                          const SizedBox(height: AppSpace.s4),
                          Ltr(
                            child: Text(
                              url.replaceFirst(RegExp('^https?://'), ''),
                              style: type.numS.copyWith(color: t.inkMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
