import 'package:flutter/widgets.dart';

/// Row of small dots along a slip edge: the perforation (FE §3.1).
class PerforationPainter extends CustomPainter {
  const PerforationPainter(this.color);

  final Color color;

  static const double gap = 8;
  static const double dot = 1.6;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final y = size.height / 2;
    for (var x = gap / 2; x < size.width; x += gap) {
      canvas.drawCircle(Offset(x, y), dot, paint);
    }
  }

  @override
  bool shouldRepaint(PerforationPainter old) => old.color != color;
}

/// Horizontal dashed rule between items and the footer.
class DashedRulePainter extends CustomPainter {
  const DashedRulePainter(this.color, {this.width = 1});

  final Color color;
  final double width;

  static const double dash = 4;
  static const double gap = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      canvas.drawLine(Offset(x, y), Offset(x + dash, y), paint);
    }
  }

  @override
  bool shouldRepaint(DashedRulePainter old) =>
      old.color != color || old.width != width;
}

/// Full-width strip painted by [painter] at a fixed height.
class PaintedStrip extends StatelessWidget {
  const PaintedStrip({required this.painter, super.key, this.height = 8});

  final CustomPainter painter;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(painter: painter),
  );
}
