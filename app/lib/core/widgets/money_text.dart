import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';

enum MoneyTone {
  neutral,

  /// Amount still owed (`stamp`).
  due,

  /// Settled (`success`).
  paid,
}

/// Integer paisa shown as `Rs 3,200` in Plex Mono with tabular figures
/// (FE §3.3). Always laid out LTR so it never reorders inside Urdu text;
/// read aloud as "3,200 rupees".
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.paisa, {
    super.key,
    this.tone = MoneyTone.neutral,
    this.style,
  });

  final int paisa;
  final MoneyTone tone;

  /// Defaults to `numM`.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = switch (tone) {
      MoneyTone.neutral => t.ink,
      MoneyTone.due => t.stamp,
      MoneyTone.paid => t.success,
    };
    return Semantics(
      label: context.l10n.rupeesSpoken(formatAmount(paisa)),
      excludeSemantics: true,
      child: Ltr(
        child: Text(
          formatMoney(paisa),
          style: (style ?? context.type.numM).copyWith(color: color),
        ),
      ),
    );
  }
}
