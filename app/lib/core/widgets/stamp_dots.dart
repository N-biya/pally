import 'package:flutter/material.dart';

/// Up to [max] small dots showing how many orders a day has (DayStrip,
/// calendar). Decorative: callers put the count in semantics.
class StampDots extends StatelessWidget {
  const StampDots({required this.count, required this.color, super.key});

  final int count;
  final Color color;

  static const int max = 4;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 6,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count.clamp(0, max); i++)
          Container(
            width: 5,
            height: 5,
            margin: const EdgeInsetsDirectional.symmetric(horizontal: 1),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
      ],
    ),
  );
}
