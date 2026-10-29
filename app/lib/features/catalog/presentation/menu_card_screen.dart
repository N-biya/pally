import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/data/business_repository.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_theme.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/presets.dart';
import 'package:parchi/core/utils/offscreen_render.dart';
import 'package:parchi/core/utils/share.dart';
import 'package:parchi/features/catalog/application/catalog_list.dart';
import 'package:parchi/features/catalog/application/menu_card.dart';
import 'package:parchi/features/catalog/presentation/widgets/menu_card.dart';
import 'package:parchi/features/catalog/presentation/widgets/menu_card_controls.dart';
import 'package:parchi/features/order_page/data/order_page_service.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Card width in logical pixels: portrait, Status-friendly at 3× render.
const _cardWidth = 360.0;

/// Catalog → "Share menu card" (GROW-01, FE §12.5): preview, EN/UR toggle,
/// share as a picture or a PDF.
class MenuCardScreen extends ConsumerStatefulWidget {
  const MenuCardScreen({
    super.key,
    this.renderImage = renderToPng,
    this.tempDir = getTemporaryDirectory,
  });

  /// Swappable for tests (real rendering needs a GPU-backed view).
  final Future<Uint8List> Function(
    Widget card, {
    required double width,
    double maxHeight,
    double pixelRatio,
  })
  renderImage;

  final Future<Directory> Function() tempDir;

  @override
  ConsumerState<MenuCardScreen> createState() => _MenuCardScreenState();
}

class _MenuCardScreenState extends ConsumerState<MenuCardScreen> {
  late String _language = context.l10n.localeName == 'ur' ? 'ur' : 'en';
  bool _busy = false;
  ThemePreset? _preset;
  final _headline = TextEditingController();
  final _stickers = <MenuSticker>[];

  @override
  void initState() {
    super.initState();
    _headline.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _headline.dispose();
    super.dispose();
  }

  /// New stickers land along the top, stepping across so they don't stack.
  void _addSticker(String emoji) => setState(() {
    final n = _stickers.length;
    _stickers.add((emoji: emoji, x: (n * .23 + .05) % 1, y: .04));
  });

  /// [card] themed and localised for the chosen language.
  Widget _inLanguage(Widget card) {
    final locale = Locale(_language);
    final preset = _preset;
    final brightness = preset == null
        ? Theme.of(context).brightness
        : Brightness.light;
    final tokens = preset?.tokens(brightness) ?? context.tokens;
    return Localizations.override(
      context: context,
      locale: locale,
      delegates: AppLocalizations.localizationsDelegates,
      child: Theme(
        data: buildAppTheme(tokens, brightness, languageCode: _language),
        child: Directionality(
          textDirection: _language == 'ur'
              ? TextDirection.rtl
              : TextDirection.ltr,
          child: card,
        ),
      ),
    );
  }

  MenuCard _card({required bool editable}) {
    final business = ref.watch(currentBusinessProvider).value;
    final entries = ref.watch(catalogEntriesProvider).value ?? const [];
    final slug = business?.publicSlug;
    return MenuCard(
      businessName: business?.name ?? '',
      lines: menuCardLines(entries, languageCode: _language),
      pageUrl: business != null && business.pageEnabled && slug != null
          ? orderPageUrl(slug)
          : null,
      headline: _headline.text,
      stickers: List.of(_stickers),
      onStickerMoved: editable
          ? (i, x, y) => setState(
              () => _stickers[i] = (emoji: _stickers[i].emoji, x: x, y: y),
            )
          : null,
      onStickerRemoved: editable
          ? (i) => setState(() => _stickers.removeAt(i))
          : null,
    );
  }

  Future<void> _share(Widget card, {required bool pdf}) async {
    setState(() => _busy = true);
    try {
      final png = await widget.renderImage(
        _inLanguage(card),
        width: _cardWidth,
        pixelRatio: 3,
      );
      final dir = await widget.tempDir();
      final File file;
      if (pdf) {
        file = File('${dir.path}/menu-$_language.pdf');
        await file.writeAsBytes(await _pdfOf(png));
      } else {
        file = File('${dir.path}/menu-$_language.png');
        await file.writeAsBytes(png);
      }
      await ref.read(sharerProvider)(files: [file.path]);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final card = _card(editable: false);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.menuCardShare)),
      body: ListView(
        padding: const EdgeInsetsDirectional.symmetric(
          vertical: AppSpace.screen,
        ),
        children: [
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'en', label: Text(l10n.languageEnglish)),
              ButtonSegment(value: 'ur', label: Text(l10n.languageUrdu)),
            ],
            selected: {_language},
            onSelectionChanged: (s) => setState(() => _language = s.first),
          ),
          const SizedBox(height: AppSpace.s16),
          Center(
            child: SizedBox(
              width: _cardWidth,
              child: _inLanguage(_card(editable: true)),
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          MenuCardControls(
            preset: _preset,
            onPreset: (p) => setState(() => _preset = p),
            headline: _headline,
            onAddSticker: _addSticker,
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy
                      ? null
                      : () => unawaited(_share(card, pdf: false)),
                  icon: const Icon(PhosphorIconsRegular.image),
                  label: Text(l10n.menuCardSharePicture),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => unawaited(_share(card, pdf: true)),
                  icon: const Icon(PhosphorIconsRegular.filePdf),
                  label: Text(l10n.menuCardSharePdf),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One A5-ish page holding the card picture (keeps Urdu shaping exact:
/// the pdf package can't shape Nastaliq).
Future<Uint8List> _pdfOf(Uint8List png) {
  final doc = pw.Document()
    ..addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        build: (_) => pw.Center(
          child: pw.Image(pw.MemoryImage(png)),
        ),
      ),
    );
  return doc.save();
}
