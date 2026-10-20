import 'package:parchi/core/l10n/formatters.dart';
import 'package:parchi/core/l10n/l10n.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/utils/phone.dart';
import 'package:parchi/features/delivery/application/delivery_list.dart';
import 'package:parchi/features/orders/application/orders_feed.dart';
import 'package:parchi/features/orders/domain/time_windows.dart';

/// The day's deliveries as a WhatsApp message for the rider (DLV-03,
/// PRD DLV-3), in the app's language. Pickups and delivered orders are
/// left out: the rider doesn't need them.
///
///     Deliveries · Tue 20 Oct
///
///     10 am–12 pm
///     #1024 Ayesha · 0300 1234567
///     House 12, DHA
///     https://maps.app.goo.gl/x
///     Collect Rs 800
String riderListText(
  DateTime day,
  List<DeliverySection> sections,
  AppLocalizations l10n,
) {
  final out = StringBuffer(
    l10n.dlvRiderTitle(formatDate(day, l10n.localeName)),
  );
  for (final s in sections) {
    if (s.pickup) continue;
    final todo = [
      for (final e in s.orders)
        if (e.order.status != OrderStatus.delivered) e,
    ];
    if (todo.isEmpty) continue;
    out
      ..writeln()
      ..writeln()
      ..write(
        s.anyTime
            ? l10n.dlvAnyTime
            : formatWindowMinutes(s.start!, s.end, l10n.localeName),
      );
    for (final e in todo) {
      final phone = e.customer?.phone;
      final address = e.order.addressText?.trim();
      final maps = mapsLinkFor(e);
      final collect = toCollect(e);
      out
        ..writeln()
        ..writeln()
        ..write('#${e.order.orderNumber} ${e.customerName}')
        ..write(phone == null ? '' : ' · ${Phone.display(phone)}');
      if (address != null && address.isNotEmpty) {
        out
          ..writeln()
          ..write(address);
      }
      // Saved link, else an address search: one tap opens Maps.
      if (maps != null) {
        out
          ..writeln()
          ..write(maps);
      }
      out
        ..writeln()
        ..write(
          collect > 0
              ? l10n.dlvRiderCollect(formatMoney(collect))
              : l10n.dlvRiderPaid,
        );
    }
  }
  return out.toString();
}
