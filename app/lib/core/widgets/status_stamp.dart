import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/order_enums.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';

extension OrderStatusLabel on OrderStatus {
  String label(AppLocalizations l10n) => switch (this) {
    OrderStatus.newOrder => l10n.statusNew,
    OrderStatus.confirmed => l10n.statusConfirmed,
    OrderStatus.preparing => l10n.statusPreparing,
    OrderStatus.ready => l10n.statusReady,
    OrderStatus.outForDelivery => l10n.statusOutForDelivery,
    OrderStatus.delivered => l10n.statusDelivered,
    OrderStatus.cancelled => l10n.statusCancelled,
  };
}

/// Rubber-stamp status chip (FE §3.2): 1.5 px border and text in the status
/// colour, rotated −3°, slightly irregular corners. When [status] changes it
/// "presses" (scale 1.25→1, −8°→−3°, ink 0.6→1, 220 ms) with a light
/// haptic; with reduced motion it only fades (100 ms).
class StatusStamp extends StatefulWidget {
  const StatusStamp(this.status, {super.key, this.pressOnMount = false});

  final OrderStatus status;

  /// Play the press animation when first shown (e.g. on the status rail).
  final bool pressOnMount;

  static const pressDuration = Duration(milliseconds: 220);
  static const reducedDuration = Duration(milliseconds: 100);
  static const double restAngle = -3 * math.pi / 180;
  static const double startAngle = -8 * math.pi / 180;

  @override
  State<StatusStamp> createState() => _StatusStampState();
}

class _StatusStampState extends State<StatusStamp>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: StatusStamp.pressDuration,
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.pressOnMount && _controller.value == 1 && !_pressed) {
      _press();
    }
  }

  bool _pressed = false;

  @override
  void didUpdateWidget(StatusStamp old) {
    super.didUpdateWidget(old);
    if (old.status != widget.status) _press();
  }

  void _press() {
    _pressed = true;
    final reduce = MediaQuery.disableAnimationsOf(context);
    _controller.duration = reduce
        ? StatusStamp.reducedDuration
        : StatusStamp.pressDuration;
    unawaited(_controller.forward(from: 0));
    if (!reduce) unawaited(HapticFeedback.lightImpact());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.type;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final (color, fill, strike) = switch (widget.status) {
      OrderStatus.newOrder => (t.info, null, false),
      OrderStatus.confirmed => (t.brand, null, false),
      OrderStatus.preparing => (t.warning, null, false),
      OrderStatus.ready => (t.success, null, false),
      OrderStatus.outForDelivery => (t.info, null, false),
      OrderStatus.delivered => (t.success, t.successSoft, false),
      OrderStatus.cancelled => (t.inkMuted, null, true),
    };
    final label = widget.status.label(context.l10n);

    final stamp = DecoratedBox(
      decoration: ShapeDecoration(
        color: fill,
        shape: JitteredStampBorder(
          side: BorderSide(color: color, width: 1.5),
          seed: widget.status.index,
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.s8,
          vertical: 3,
        ),
        child: Text(
          type.uppercaseStamps ? label.toUpperCase() : label,
          maxLines: 1,
          style: type.stamp.copyWith(
            color: color,
            decoration: strike ? TextDecoration.lineThrough : null,
            decorationColor: color,
          ),
        ),
      ),
    );

    return Semantics(
      label: label,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final p = _controller.value;
          if (reduce) return Opacity(opacity: p, child: child);
          final eased = Curves.easeOutBack.transform(p);
          return Opacity(
            opacity: 0.6 + 0.4 * p,
            child: Transform.rotate(
              angle:
                  StatusStamp.startAngle +
                  (StatusStamp.restAngle - StatusStamp.startAngle) * eased,
              child: Transform.scale(scale: 1.25 - 0.25 * eased, child: child),
            ),
          );
        },
        child: stamp,
      ),
    );
  }
}

/// Rounded-rect border whose corners are nudged by up to 1 px. The jitter
/// comes from [seed], so it is fixed per status, not random per frame.
class JitteredStampBorder extends OutlinedBorder {
  const JitteredStampBorder({super.side, this.seed = 0, this.radius = 3});

  final int seed;
  final double radius;

  List<Offset> get _jitter {
    final rng = math.Random(seed);
    return List.generate(
      4,
      (_) => Offset(rng.nextDouble() * 2 - 1, rng.nextDouble() * 2 - 1),
    );
  }

  Path _path(Rect rect) {
    final j = _jitter;
    final r = radius;
    final tl = rect.topLeft + j[0];
    final tr = rect.topRight + j[1];
    final br = rect.bottomRight + j[2];
    final bl = rect.bottomLeft + j[3];
    return Path()
      ..moveTo(tl.dx + r, tl.dy)
      ..lineTo(tr.dx - r, tr.dy)
      ..quadraticBezierTo(tr.dx, tr.dy, tr.dx, tr.dy + r)
      ..lineTo(br.dx, br.dy - r)
      ..quadraticBezierTo(br.dx, br.dy, br.dx - r, br.dy)
      ..lineTo(bl.dx + r, bl.dy)
      ..quadraticBezierTo(bl.dx, bl.dy, bl.dx, bl.dy - r)
      ..lineTo(tl.dx, tl.dy + r)
      ..quadraticBezierTo(tl.dx, tl.dy, tl.dx + r, tl.dy)
      ..close();
  }

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  JitteredStampBorder scale(double t) =>
      JitteredStampBorder(side: side.scale(t), seed: seed, radius: radius * t);

  @override
  JitteredStampBorder copyWith({BorderSide? side}) =>
      JitteredStampBorder(side: side ?? this.side, seed: seed, radius: radius);
}
