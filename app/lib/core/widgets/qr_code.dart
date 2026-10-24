import 'package:flutter/material.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:qr/qr.dart';

/// A QR code for [data], drawn in `ink` on `paperRaised` with a quiet zone.
class QrCodeView extends StatelessWidget {
  const QrCodeView({required this.data, super.key, this.size = 220});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final code = QrImage(
      QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M),
    );
    return Semantics(
      label: data,
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _QrPainter(code, ink: t.ink, paper: t.paperRaised),
        ),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.code, {required this.ink, required this.paper});

  final QrImage code;
  final Color ink;
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) {
    const quiet = 4;
    final cells = code.moduleCount + quiet * 2;
    final cell = size.width / cells;
    canvas.drawRect(Offset.zero & size, Paint()..color = paper);
    final dark = Paint()..color = ink;
    for (var y = 0; y < code.moduleCount; y++) {
      for (var x = 0; x < code.moduleCount; x++) {
        if (code.isDark(y, x)) {
          canvas.drawRect(
            Rect.fromLTWH((x + quiet) * cell, (y + quiet) * cell, cell, cell),
            dark,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) =>
      old.code != code || old.ink != ink || old.paper != paper;
}
