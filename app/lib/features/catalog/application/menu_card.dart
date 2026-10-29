import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/features/catalog/application/catalog_list.dart';

/// One menu-card line: the name in the card's language and its price.
typedef MenuCardLine = ({String name, String price});

/// What the menu card shows (GROW-01): active products shown on the order
/// page, in catalog order. Urdu cards use the Urdu name when there is one.
List<MenuCardLine> menuCardLines(
  List<CatalogEntry> entries, {
  required String languageCode,
}) => [
  for (final e in entries)
    if (e.product.isActive && e.product.isPublic)
      (
        name: languageCode == 'ur'
            ? (e.product.nameUr ?? e.product.name)
            : e.product.name,
        price: e.minPaisa == e.maxPaisa
            ? formatMoney(e.minPaisa)
            : '${formatMoney(e.minPaisa)}–${formatAmount(e.maxPaisa)}',
      ),
];
