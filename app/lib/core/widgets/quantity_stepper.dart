import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// − [mono number] + (FE §3.7). 48 dp buttons; long-press repeats.
/// Supports decimals (e.g. 0.5 kg) via [step] and [decimals].
class QuantityStepper extends StatefulWidget {
  const QuantityStepper({
    required this.value,
    required this.onChanged,
    super.key,
    this.step = 1,
    this.min = 0,
    this.max = 9999,
    this.decimals = 0,
    this.unit,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final double step;
  final double min;
  final double max;

  /// Digits after the decimal point; 0 for whole items.
  final int decimals;

  /// Optional unit after the number, e.g. "kg".
  final String? unit;

  static const repeatEvery = Duration(milliseconds: 120);

  @override
  State<QuantityStepper> createState() => _QuantityStepperState();
}

class _QuantityStepperState extends State<QuantityStepper> {
  Timer? _repeat;
  late double _value = widget.value;

  @override
  void didUpdateWidget(QuantityStepper old) {
    super.didUpdateWidget(old);
    if (_repeat == null) _value = widget.value;
  }

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  bool _canStep(int dir) => dir > 0 ? _value < widget.max : _value > widget.min;

  void _step(int dir) {
    if (!_canStep(dir)) {
      _stopRepeat();
      return;
    }
    // Round to avoid 0.1 + 0.2 drift.
    final factor = _pow10(widget.decimals);
    final next = ((_value + dir * widget.step) * factor).round() / factor;
    _value = next.clamp(widget.min, widget.max);
    widget.onChanged(_value);
    unawaited(HapticFeedback.selectionClick());
  }

  void _startRepeat(int dir) {
    _step(dir);
    _repeat = Timer.periodic(QuantityStepper.repeatEvery, (_) => _step(dir));
  }

  void _stopRepeat() {
    _repeat?.cancel();
    _repeat = null;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final text = widget.value.toStringAsFixed(widget.decimals);

    Widget button(int dir, IconData icon, String label) {
      final enabled = _canStep(dir);
      return Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: GestureDetector(
          onTap: enabled ? () => _step(dir) : null,
          onLongPressStart: enabled ? (_) => _startRepeat(dir) : null,
          onLongPressEnd: (_) => _stopRepeat(),
          onLongPressCancel: _stopRepeat,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: t.paperSunken,
              borderRadius: BorderRadius.circular(AppRadius.button),
            ),
            child: Icon(icon, color: enabled ? t.ink : t.inkFaint),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(-1, PhosphorIconsRegular.minus, l10n.decrease),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 56),
          child: Ltr(
            child: Text(
              widget.unit == null ? text : '$text ${widget.unit}',
              textAlign: TextAlign.center,
              style: context.type.numM,
            ),
          ),
        ),
        button(1, PhosphorIconsRegular.plus, l10n.increase),
      ],
    );
  }
}

double _pow10(int n) {
  var r = 1.0;
  for (var i = 0; i < n; i++) {
    r *= 10;
  }
  return r;
}
