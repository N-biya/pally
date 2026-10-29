/// Enums mirroring the Postgres enums in ARCH §4.1. [DbEnum.dbValue] is the
/// exact string stored in Drift and sent to Supabase.
abstract interface class DbEnum {
  String get dbValue;
}

/// Looks up an enum by its [DbEnum.dbValue]; throws on unknown values so bad
/// data is caught at the boundary instead of silently mis-mapped.
T dbEnumFrom<T extends DbEnum>(List<T> values, String raw) => values.firstWhere(
  (v) => v.dbValue == raw,
  orElse: () => throw FormatException('Unknown $T value', raw),
);

enum BusinessType implements DbEnum {
  bakery('bakery'),
  food('food'),
  clothing('clothing'),
  crafts('crafts'),
  other('other')
  ;

  const BusinessType(this.dbValue);
  @override
  final String dbValue;
}

/// Order lifecycle (FE §3.2).
enum OrderStatus implements DbEnum {
  newOrder('new'),
  confirmed('confirmed'),
  preparing('preparing'),
  ready('ready'),
  outForDelivery('out_for_delivery'),
  delivered('delivered'),
  cancelled('cancelled')
  ;

  const OrderStatus(this.dbValue);
  @override
  final String dbValue;
}

enum OrderSource implements DbEnum {
  whatsappText('whatsapp_text'),
  whatsappVoice('whatsapp_voice'),
  paste('paste'),
  manual('manual'),
  web('web')
  ;

  const OrderSource(this.dbValue);
  @override
  final String dbValue;
}

/// How the order reaches the customer (`delivery_type`).
enum DeliveryType implements DbEnum {
  delivery('delivery'),
  pickup('pickup')
  ;

  const DeliveryType(this.dbValue);
  @override
  final String dbValue;
}

enum PaymentMethod implements DbEnum {
  cash('cash'),
  jazzcash('jazzcash'),
  easypaisa('easypaisa'),
  bankTransfer('bank_transfer'),
  other('other')
  ;

  const PaymentMethod(this.dbValue);
  @override
  final String dbValue;
}

enum PaymentKind implements DbEnum {
  advance('advance'),
  partial('partial'),
  finalPayment('final'),
  refund('refund')
  ;

  const PaymentKind(this.dbValue);
  @override
  final String dbValue;
}

enum TemplateKind implements DbEnum {
  confirmation('confirmation'),
  askMissingInfo('ask_missing_info'),
  paymentReminder('payment_reminder'),
  ready('ready'),
  outForDelivery('out_for_delivery'),
  thankYou('thank_you'),
  winBack('win_back'),
  custom('custom')
  ;

  const TemplateKind(this.dbValue);
  @override
  final String dbValue;
}

enum ProductUnit implements DbEnum {
  piece('piece'),
  kg('kg'),
  lb('lb'),
  dozen('dozen'),
  set('set'),
  suit('suit'),
  box('box'),
  custom('custom')
  ;

  const ProductUnit(this.dbValue);
  @override
  final String dbValue;
}

/// Derived locally from total vs. payments (ARCH §4.4); not synced.
enum PaymentStatus implements DbEnum {
  unpaid('unpaid'),
  partial('partial'),
  paid('paid'),
  overpaid('overpaid')
  ;

  const PaymentStatus(this.dbValue);
  @override
  final String dbValue;
}

/// Local-only capture draft lifecycle (ARCH §4.2).
enum CaptureDraftStatus implements DbEnum {
  queued('queued'),
  parsing('parsing'),
  readyForReview('ready_for_review'),
  failed('failed'),
  discarded('discarded'),
  saved('saved')
  ;

  const CaptureDraftStatus(this.dbValue);
  @override
  final String dbValue;
}

enum CaptureInputType implements DbEnum {
  text('text'),
  audio('audio'),
  image('image')
  ;

  const CaptureInputType(this.dbValue);
  @override
  final String dbValue;
}

/// Outbox operation (ARCH §5).
enum OutboxOp implements DbEnum {
  upsert('upsert'),
  delete('delete')
  ;

  const OutboxOp(this.dbValue);
  @override
  final String dbValue;
}

/// Expense log categories (V2-G-02).
enum ExpenseCategory implements DbEnum {
  ingredients('ingredients'),
  packaging('packaging'),
  delivery('delivery'),
  other('other')
  ;

  const ExpenseCategory(this.dbValue);
  @override
  final String dbValue;
}

/// Ingredient units (V2-C-01); the shopping list adds kg to g and l to ml.
enum IngredientUnit implements DbEnum {
  g('g'),
  kg('kg'),
  ml('ml'),
  l('l'),
  pcs('pcs')
  ;

  const IngredientUnit(this.dbValue);
  @override
  final String dbValue;
}
