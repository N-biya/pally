import 'package:parchi/core/models/order_enums.dart';
import 'package:parchi/core/widgets/parchi_slip.dart';

/// Sat 17 Oct 2026, 4–6 pm Karachi.
final sampleStart = DateTime.utc(2026, 10, 17, 11);
final sampleEnd = DateTime.utc(2026, 10, 17, 13);

SlipData sampleSlip({
  bool overdue = false,
  OrderStatus status = OrderStatus.confirmed,
  String customerName = 'Ayesha Khan',
  String place = 'DHA Phase 5',
}) => SlipData(
  orderNumber: 1024,
  customerName: customerName,
  status: status,
  items: const [
    (quantity: '1', name: 'Chocolate cake (2 lb)'),
    (quantity: '12', name: 'Cupcakes'),
    (quantity: '6', name: 'Brownies'),
  ],
  fulfilment: Fulfilment.delivery,
  place: place,
  totalPaisa: 480000,
  duePaisa: 280000,
  payment: PaymentStatus.partial,
  dueStart: sampleStart,
  dueEnd: sampleEnd,
  overdue: overdue,
);
