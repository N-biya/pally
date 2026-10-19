import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/models/business.dart';

/// A delivery window in minutes since midnight (Karachi).
typedef TimeWindow = ({int start, int end});

/// Defaults until the seller edits them (PRD SET-4): morning, afternoon,
/// evening.
const List<TimeWindow> defaultTimeWindows = [
  (start: 9 * 60, end: 12 * 60),
  (start: 12 * 60, end: 17 * 60),
  (start: 17 * 60, end: 21 * 60),
];

/// The seller's presets from `businesses.settings.timeWindows`
/// (`[{"start": 540, "end": 720}, …]`), else [defaultTimeWindows].
List<TimeWindow> timeWindowPresets(Business? business) {
  final raw = business?.settings['timeWindows'];
  if (raw is! List) return defaultTimeWindows;
  final out = <TimeWindow>[
    for (final w in raw)
      if (w is Map &&
          w['start'] is int &&
          w['end'] is int &&
          (w['start'] as int) < (w['end'] as int))
        (start: w['start'] as int, end: w['end'] as int),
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
