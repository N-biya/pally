import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/models/business.dart';

/// A delivery window in minutes since midnight (Karachi), with the
/// seller's own name for it when they gave one ("Morning").
typedef TimeWindow = ({int start, int end, String? label});

/// Defaults until the seller edits them (PRD SET-4): morning, afternoon,
/// evening. Unlabelled, so they read as times in either language.
const List<TimeWindow> defaultTimeWindows = [
  (start: 9 * 60, end: 12 * 60, label: null),
  (start: 12 * 60, end: 17 * 60, label: null),
  (start: 17 * 60, end: 21 * 60, label: null),
];

/// `"09:00"` → 540; null when it isn't `HH:MM`.
int? parseHhMm(Object? v) {
  if (v is! String) return null;
  final m = RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$').firstMatch(v.trim());
  return m == null ? null : int.parse(m[1]!) * 60 + int.parse(m[2]!);
}

/// The seller's presets from `businesses.settings.timeWindows` (ARCH
/// §4.3: `[{"label": "Morning", "start": "09:00", "end": "12:00"}, …]`),
/// else [defaultTimeWindows]. Malformed entries are skipped.
List<TimeWindow> timeWindowPresets(Business? business) {
  final raw = business?.settings['timeWindows'];
  if (raw is! List) return defaultTimeWindows;
  final out = <TimeWindow>[
    for (final w in raw)
      if (w is Map)
        if ((parseHhMm(w['start']), parseHhMm(w['end'])) case (
          final int start,
          final int end,
        ) when start < end)
          (
            start: start,
            end: end,
            label: w['label'] is String && (w['label'] as String).trim() != ''
                ? (w['label'] as String).trim()
                : null,
          ),
  ];
  return out.isEmpty ? defaultTimeWindows : out;
}

/// Minutes since Karachi midnight → an instant on an arbitrary day, for
/// the time formatters (Karachi is UTC+5, no DST).
DateTime minutesToInstant(int minutes) =>
    DateTime.utc(2000).add(Duration(minutes: minutes - 5 * 60));

/// `9 am–12 pm`, or a single time when [end] is null.
String formatWindowMinutes(int start, int? end, String locale) =>
    formatTimeWindow(
      minutesToInstant(start),
      end == null ? null : minutesToInstant(end),
      locale,
    );
