import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';
import 'package:parchi/features/orders/presentation/slip_mapping.dart';
import 'package:parchi/features/prep/domain/prep_aggregation.dart';
import 'package:share_plus/share_plus.dart';

/// The prep list as plain text for a helper (PRP-03, PRP-5):
///
///     Prep list · Tue 20 Oct
///     7 × Chocolate cake — 2 lb
///         #1024 “Happy Birthday Ali”
///     60 × Cupcakes (NEW)
String prepListText(
  DateTime day,
  List<PrepGroup> groups,
  AppLocalizations l10n, {
  required bool byWindow,
}) {
  final out = StringBuffer(
    l10n.prepTextTitle(formatDate(day, l10n.localeName)),
  );
  for (final g in groups) {
    if (byWindow) {
      out
        ..writeln()
        ..writeln()
        ..write(
          g.anyTime
              ? l10n.prepAnyTime
              : formatWindowMinutes(g.start!, g.end, l10n.localeName),
        );
    }
    for (final line in g.lines) {
      final name = line.variantName == null
          ? line.name
          : '${line.name} — ${line.variantName}';
      out
        ..writeln()
        ..write('${formatQuantity(line.quantity)} × $name')
        ..write(line.fromNew ? ' (${l10n.prepNewTag})' : '');
      for (final n in line.notes) {
        out
          ..writeln()
          ..write('    #${n.orderNumber} “${n.note}”');
      }
    }
  }
  return out.toString();
}

/// Opens the system share sheet with [text] or image [files].
typedef Sharer = Future<void> Function({String? text, List<String> files});

Future<void> shareWithSystem({String? text, List<String> files = const []}) =>
    SharePlus.instance.share(
      ShareParams(
        text: text,
        files: [for (final f in files) XFile(f, mimeType: 'image/png')],
      ),
    );

final sharerProvider = Provider<Sharer>((ref) => shareWithSystem);
