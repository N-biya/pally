import 'package:flutter/painting.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Swaps the placeholder colours used in the SVG files for theme tokens.
class TokenColorMapper extends ColorMapper {
  const TokenColorMapper({required this.brand, required this.accent});

  final Color brand;
  final Color accent;

  /// Placeholder colours in the SVG sources.
  static const sourceBrand = Color(0xFF0000FF);
  static const sourceAccent = Color(0xFFFF0000);

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) {
    if (color == sourceBrand) return brand;
    if (color == sourceAccent) return accent;
    return color;
  }

  @override
  bool operator ==(Object other) =>
      other is TokenColorMapper &&
      other.brand == brand &&
      other.accent == accent;

  @override
  int get hashCode => Object.hash(brand, accent);
}
