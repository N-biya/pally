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

/// Dotted leader along the baseline, ledger style (`Revenue ……… Rs 86,400`).
class DottedLeaderPainter extends CustomPainter {
  const DottedLeaderPainter(this.color);

  final Color color;

  static const double step = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = step / 2; x < size.width; x += step) {
      canvas.drawCircle(Offset(x, size.height - 1), 1, paint);
    }
  }

  @override
  bool shouldRepaint(DottedLeaderPainter old) => old.color != color;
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

/// Dashed rounded-rectangle outline (AI "not sure"/"missing" fields).
class DashedRRectPainter extends CustomPainter {
  const DashedRRectPainter(this.color, {this.radius = 12, this.width = 1.5});

  final Color color;
  final double radius;
  final double width;

  static const double dash = 5;
  static const double gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..style = PaintingStyle.stroke;
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(width / 2),
      Radius.circular(radius),
    );
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedRRectPainter old) =>
      old.color != color || old.radius != radius || old.width != width;
}
