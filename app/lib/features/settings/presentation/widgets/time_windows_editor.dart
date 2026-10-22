import 'package:flutter/material.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/theme/app_tokens.dart';
import 'package:parchi/core/theme/app_typography.dart';
import 'package:parchi/core/widgets/ltr.dart';
import 'package:parchi/core/widgets/parchi_button.dart';
import 'package:parchi/core/widgets/parchi_input.dart';
import 'package:parchi/features/orders/domain/time_windows.dart'
    show formatWindowMinutes;
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// `540` → `"09:00"` (ARCH §4.3 `settings.timeWindows`).
String hhMm(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// One preset being edited; [label] is the optional name.
class WindowDraft {
  WindowDraft(this.start, this.end, String? label)
    : label = TextEditingController(text: label);

  int start;
  int end;
  final TextEditingController label;

  bool get valid => start < end;

  Map<String, String> toSetting() => {
    if (label.text.trim().isNotEmpty) 'label': label.text.trim(),
    'start': hhMm(start),
    'end': hhMm(end),
  };
}

/// Editable delivery-window presets (PRD SET-4). Mutates [windows] in place
/// and calls [onChanged] so the parent rebuilds; the parent disposes the
/// remaining drafts' controllers.
class TimeWindowsEditor extends StatelessWidget {
  const TimeWindowsEditor({
    required this.windows,
    required this.onChanged,
    super.key,
  });

  final List<WindowDraft> windows;
  final VoidCallback onChanged;

  Future<void> _pick(
    BuildContext context,
    WindowDraft w, {
    required bool end,
  }) async {
    final m = end ? w.end : w.start;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    if (t == null) return;
    final v = t.hour * 60 + t.minute;
    end ? w.end = v : w.start = v;
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.tokens;
    final locale = l10n.localeName;
    Widget time(WindowDraft w, {required bool end}) => TextButton(
      onPressed: () => _pick(context, w, end: end),
      child: Ltr(
        child: Text(
          formatWindowMinutes(end ? w.end : w.start, null, locale),
          style: context.type.numM,
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final w in windows)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ParchiInput(
                        label: l10n.settingsWindowLabel,
                        controller: w.label,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.delete,
                      icon: Icon(PhosphorIconsRegular.trash, color: t.inkMuted),
                      onPressed: windows.length == 1
                          ? null
                          : () {
                              windows.remove(w);
                              w.label.dispose();
                              onChanged();
                            },
                    ),
                  ],
                ),
                Row(
                  children: [
                    time(w, end: false),
                    const Text('–'),
                    time(w, end: true),
                    if (!w.valid)
                      Expanded(
                        child: Text(
                          l10n.settingsWindowInvalid,
                          style: context.type.caption.copyWith(
                            color: t.danger,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ParchiButton(
            label: l10n.settingsAddWindow,
            variant: ParchiButtonVariant.text,
            icon: const Icon(PhosphorIconsRegular.plus),
            onPressed: () {
              final from = windows.isEmpty ? 9 * 60 : windows.last.end;
              windows.add(
                WindowDraft(from, (from + 180).clamp(0, 23 * 60 + 59), null),
              );
              onChanged();
            },
          ),
        ),
      ],
    );
  }
}
