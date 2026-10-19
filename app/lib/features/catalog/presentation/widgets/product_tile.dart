import 'dart:io';

import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/features/catalog/application/catalog_list.dart';

/// Catalog row (FE §5.15): photo or initial, name, price range, variants,
/// capacity; "Archived" tag when inactive.
class ProductTile extends StatelessWidget {
  const ProductTile({
    required this.entry,
    required this.onTap,
    super.key,
    this.trailing,
  });

  final CatalogEntry entry;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final l10n = context.l10n;
    final p = entry.product;
    final urdu = Localizations.localeOf(context).languageCode == 'ur';
    final name = urdu && (p.nameUr?.isNotEmpty ?? false) ? p.nameUr! : p.name;
    final price = entry.minPaisa == entry.maxPaisa
        ? formatMoney(entry.minPaisa)
        : '${formatMoney(entry.minPaisa)}–${formatAmount(entry.maxPaisa)}';
    final meta = [
      l10n.variantsCount(entry.variants.where((v) => v.isActive).length),
      if (p.dailyCapacity != null) l10n.capacityPerDay(_trim(p.dailyCapacity!)),
    ].join(' · ');

    return Material(
      color: t.paperRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.slip),
        side: BorderSide(color: t.rule),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.slip),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.s12),
          child: Row(
            children: [
              _Thumb(name: name, imagePath: p.imagePath),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: type.bodyL.copyWith(
                        fontWeight: FontWeight.w600,
                        color: p.isActive ? t.ink : t.inkMuted,
                      ),
                    ),
                    Ltr(child: Text(price, style: type.numS)),
                    Text(meta, style: type.caption),
                    if (!p.isActive)
                      Text(
                        l10n.catalogArchived,
                        style: type.caption.copyWith(
                          color: t.inkMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }

  static String _trim(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.name, required this.imagePath});

  final String name;
  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const size = 56.0;
    final path = imagePath;
    if (path != null && File(path).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: Image.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: 168,
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: t.paperSunken,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        style: context.type.titleM.copyWith(color: t.brand),
      ),
    );
  }
}
