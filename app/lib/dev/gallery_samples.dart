import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';

/// Sample data for the gallery (debug only).
abstract final class GallerySamples {
  /// Sat 17 Oct 2026, 4–6 pm Karachi.
  static final start = DateTime.utc(2026, 10, 17, 11);
  static final end = DateTime.utc(2026, 10, 17, 13);

  static SlipData slip({
    bool urdu = false,
    OrderStatus status = OrderStatus.confirmed,
    bool overdue = false,
    DeliveryType deliveryType = DeliveryType.delivery,
    int duePaisa = 280000,
    PaymentStatus payment = PaymentStatus.partial,
  }) => SlipData(
    orderNumber: 1024,
    customerName: urdu ? 'عائشہ خان' : 'Ayesha Khan',
    status: status,
    items: [
      (
        quantity: '1',
        name: urdu ? 'چاکلیٹ کیک (2 پاؤنڈ)' : 'Chocolate cake (2 lb)',
      ),
      (quantity: '12', name: urdu ? 'کپ کیک' : 'Cupcakes'),
      (quantity: '0.5 kg', name: urdu ? 'براؤنیز' : 'Brownies'),
    ],
    deliveryType: deliveryType,
    place: urdu ? 'ڈی ایچ اے فیز 5' : 'DHA Phase 5',
    totalPaisa: 480000,
    duePaisa: duePaisa,
    payment: payment,
    dueStart: start,
    dueEnd: end,
    overdue: overdue,
  );
}
