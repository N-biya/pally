import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/theme/custom_swatches.dart';
import 'package:parchi/core/widgets/parchi_button.dart';

/// Swatch grid with an HSV picker behind "More colours" (FE §2.3).
/// Resolves to the picked colour, or null when dismissed.
Future<Color?> showColourPicker(
  BuildContext context, {
  required String title,
  required Color initial,
}) => showModalBottomSheet<Color>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _ColourPicker(title: title, initial: initial),
);

class _ColourPicker extends StatefulWidget {
  const _ColourPicker({required this.title, required this.initial});

  final String title;
  final Color initial;

  @override
  State<_ColourPicker> createState() => _ColourPickerState();
}

class _ColourPickerState extends State<_ColourPicker> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initial);
  bool _more = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    Widget slider(
      String label,
      double value,
      double max,
      HSVColor Function(double) to,
    ) => Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(label, style: context.type.caption),
        ),
        Expanded(
          child: Slider(
            value: value,
            max: max,
            onChanged: (v) => setState(() => _hsv = to(v)),
          ),
        ),
      ],
    );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpace.screen,
          0,
          AppSpace.screen,
          AppSpace.screen,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: context.type.titleM),
            const SizedBox(height: AppSpace.s16),
            GridView.count(
              crossAxisCount: 6,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: AppSpace.s12,
              crossAxisSpacing: AppSpace.s12,
              children: [
                for (final c in customSwatches)
                  Semantics(
                    button: true,
                    label: '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16)}',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.pop(context, c),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: c == widget.initial ? t.ink : t.rule,
                            width: c == widget.initial ? 3 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.s8),
            if (!_more)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ParchiButton(
                  label: l10n.appearanceMoreColours,
                  variant: ParchiButtonVariant.text,
                  onPressed: () => setState(() => _more = true),
                ),
              )
            else ...[
              const SizedBox(height: AppSpace.s8),
              Container(
                height: AppSpace.s40,
                decoration: BoxDecoration(
                  color: _hsv.toColor(),
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                ),
              ),
              slider(l10n.appearanceHue, _hsv.hue, 360, _hsv.withHue),
              slider(
                l10n.appearanceSaturation,
                _hsv.saturation,
                1,
                _hsv.withSaturation,
              ),
              slider(l10n.appearanceBrightness, _hsv.value, 1, _hsv.withValue),
              ParchiButton(
                label: l10n.appearanceUseColour,
                expand: true,
                onPressed: () => Navigator.pop(context, _hsv.toColor()),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
