import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/illustration_colors.dart';

/// Line illustrations in `assets/illustrations/` (FE §2.7). Placeholder
/// art for now; REL-04 replaces the files with final drawings.
enum Illustration {
  signIn('sign_in'),
  businessBakery('business_bakery'),
  businessCatering('business_catering'),
  businessClothing('business_clothing'),
  businessCrafts('business_crafts'),
  businessOther('business_other'),
  emptyToday('empty_today'),
  emptyOrders('empty_orders'),
  emptyCustomers('empty_customers'),
  emptyCatalog('empty_catalog'),
  offline('offline'),
  queuedCapture('queued_capture'),
  prepEmpty('prep_empty'),
  successStamp('success_stamp')
  ;

  const Illustration(this.file);

  final String file;

  String get asset => 'assets/illustrations/$file.svg';
}

/// Renders an [Illustration] recoloured from the active tokens: strokes in
/// `brand`, the single accent in `stamp`, so art follows custom themes.
/// Decorative, so hidden from screen readers.
class AppIllustration extends StatelessWidget {
  const AppIllustration(this.illustration, {super.key, this.size = 120});

  final Illustration illustration;

  /// Width; height follows the 120×96 artboard.
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SvgPicture.asset(
      illustration.asset,
      width: size,
      height: size * 0.8,
      excludeFromSemantics: true,
      colorMapper: TokenColorMapper(brand: t.brand, accent: t.stamp),
    );
  }
}
