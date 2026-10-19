import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/widgets/parchi_input.dart';

/// "Customers also call it" chip input (FE §5.15, PRD CAT-3). Typing a
/// comma or pressing done adds a chip; chips are deletable.
class AliasChips extends StatefulWidget {
  const AliasChips({required this.aliases, required this.onChanged, super.key});

  final List<String> aliases;
  final ValueChanged<List<String>> onChanged;

  @override
  State<AliasChips> createState() => _AliasChipsState();
}

class _AliasChipsState extends State<AliasChips> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _add(String raw) {
    final next = [...widget.aliases];
    for (final part in raw.split(RegExp('[,،]'))) {
      final a = part.trim();
      final exists = next.any((x) => x.toLowerCase() == a.toLowerCase());
      if (a.isNotEmpty && !exists) next.add(a);
    }
    _input.clear();
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ParchiInput(
          label: l10n.productAliases,
          hint: l10n.productAliasesHint,
          controller: _input,
          textInputAction: TextInputAction.done,
          onChanged: (v) {
            if (v.contains(',') || v.contains('،')) _add(v);
          },
          onSubmitted: _add,
        ),
        if (widget.aliases.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s8),
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s4,
            children: [
              for (final a in widget.aliases)
                InputChip(
                  label: Text(a),
                  onDeleted: () => widget.onChanged(
                    widget.aliases.where((x) => x != a).toList(),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
