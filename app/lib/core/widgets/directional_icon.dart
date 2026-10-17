import 'package:flutter/widgets.dart';

/// An icon that mirrors in RTL: arrows, carets, send (FE §2.6). Use plain
/// [Icon] for non-directional icons (clock, cake) so they never flip.
class DirectionalIcon extends StatelessWidget {
  const DirectionalIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
  });

  final IconData icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Transform.flip(
      flipX: rtl,
      child: Icon(icon, size: size, color: color, semanticLabel: semanticLabel),
    );
  }
}
