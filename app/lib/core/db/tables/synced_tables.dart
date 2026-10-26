import 'package:drift/drift.dart';
import 'package:parchi/core/db/converters.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/transaction_ref.dart';

/// Columns every synced table shares (ARCH §4). Money columns are `int`
/// paisa; quantities are `real` rounded to 2 dp. No local foreign keys:
/// rows can arrive from sync in any order, the server enforces integrity.
mixin SyncedColumns on Table {
  TextColumn get id => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// Set by the server; null until the row has been pulled/pushed.
  DateTimeColumn get serverUpdatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Tenant-scoped tables carry `business_id` (RLS key on the server).
mixin BusinessScoped on Table {
  TextColumn get businessId => text()();
}

@DataClassName('BusinessRow')
class Businesses extends Table with SyncedColumns {
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get type =>
      text().map(const DbEnumConverter(BusinessType.values))();
  TextColumn get ownerName => text().nullable()();
  TextColumn get whatsappPhone => text().nullable()();
  TextColumn get currency => text().withDefault(const Constant('PKR'))();
  TextColumn get timezone =>
      text().withDefault(const Constant('Asia/Karachi'))();
  IntColumn get defaultDeliveryCharge =>
      integer().withDefault(const Constant(0))();
  TextColumn get settings =>
      text().map(const JsonMapConverter()).withDefault(const Constant('{}'))();
  IntColumn get aiDailyQuota => integer().withDefault(const Constant(60))();

  /// Order page (WEB-01). The slug is set only by `set_public_slug` on the
  /// server, so it is pulled but never pushed.
  TextColumn get publicSlug => text().nullable()();
  BoolColumn get pageEnabled => boolean().withDefault(const Constant(false))();
  DateTimeColumn get pagePausedUntil => dateTime().nullable()();
  TextColumn get pageSettings =>
      text().map(const JsonMapConverter()).withDefault(const Constant('{}'))();
}

@DataClassName('ProductRow')
class Products extends Table with SyncedColumns, BusinessScoped {
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get nameUr => text().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get unit => text()
      .map(const DbEnumConverter(ProductUnit.values))
      .withDefault(const Constant('piece'))();
  TextColumn get unitLabel => text().nullable()();
  IntColumn get basePrice => integer().withDefault(const Constant(0))();
  TextColumn get aliases => text()
      .map(const StringListConverter())
      .withDefault(const Constant('[]'))();
  RealColumn get dailyCapacity => real().nullable()();
  TextColumn get imagePath => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  /// Shown on the order page (WEB-01); hidden by default.
  BoolColumn get isPublic => boolean().withDefault(const Constant(false))();

  /// Uploaded copy of the photo for the order page:
  /// `product-images/{business_id}/{product_id}.jpg`.
  TextColumn get publicImagePath => text().nullable()();
}

@DataClassName('ProductVariantRow')
@TableIndex(name: 'product_variants_product_idx', columns: {#productId})
class ProductVariants extends Table with SyncedColumns, BusinessScoped {
  TextColumn get productId => text()();
  TextColumn get name => text()();
  IntColumn get price => integer()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

@DataClassName('CustomerRow')
class Customers extends Table with SyncedColumns, BusinessScoped {
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get notes => text().nullable()();
}

@DataClassName('CustomerAddressRow')
@TableIndex(name: 'customer_addresses_customer_idx', columns: {#customerId})
class CustomerAddresses extends Table with SyncedColumns, BusinessScoped {
  TextColumn get customerId => text()();
  TextColumn get label => text().nullable()();
  TextColumn get addressText => text()();
  TextColumn get area => text().nullable()();
  TextColumn get mapsUrl => text().nullable()();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
}

@DataClassName('OrderRow')
@TableIndex(
  name: 'orders_business_date_idx',
  columns: {#businessId, #deliveryDate},
)
@TableIndex(name: 'orders_customer_idx', columns: {#customerId})
class Orders extends Table with SyncedColumns, BusinessScoped {
  IntColumn get orderNumber => integer()();
  TextColumn get customerId => text().nullable()();
  TextColumn get status => text()
      .map(const DbEnumConverter(OrderStatus.values))
      .withDefault(const Constant('new'))();
  TextColumn get source =>
      text().map(const DbEnumConverter(OrderSource.values))();
  TextColumn get deliveryType => text()
      .map(const DbEnumConverter(DeliveryType.values))
      .withDefault(const Constant('delivery'))();
  TextColumn get deliveryDate =>
      text().map(const DateOnlyConverter()).nullable()();

  /// Minutes since midnight (server `time`).
  IntColumn get windowStart => integer().nullable()();
  IntColumn get windowEnd => integer().nullable()();
  TextColumn get addressText => text().nullable()();
  TextColumn get mapsUrl => text().nullable()();
  IntColumn get deliveryCharge => integer().withDefault(const Constant(0))();
  IntColumn get discount => integer().withDefault(const Constant(0))();
  IntColumn get subtotal => integer().withDefault(const Constant(0))();
  IntColumn get total => integer().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  TextColumn get rawMessage => text().nullable()();
  TextColumn get parseJobId => text().nullable()();
  TextColumn get cancelledReason => text().nullable()();
  DateTimeColumn get confirmedAt => dateTime().nullable()();
  DateTimeColumn get deliveredAt => dateTime().nullable()();

  /// Local-only cache (ARCH §4.2), recomputed on order/item/payment change.
  TextColumn get paymentStatus => text()
      .map(const DbEnumConverter(PaymentStatus.values))
      .withDefault(const Constant('unpaid'))();
}

@DataClassName('OrderItemRow')
@TableIndex(name: 'order_items_order_idx', columns: {#orderId})
class OrderItems extends Table with SyncedColumns, BusinessScoped {
  TextColumn get orderId => text()();
  TextColumn get productId => text().nullable()();
  TextColumn get variantId => text().nullable()();
  TextColumn get itemName => text()();
  TextColumn get variantName => text().nullable()();
  RealColumn get quantity => real()();
  IntColumn get unitPrice => integer()();
  IntColumn get lineTotal => integer()();
  TextColumn get customNote => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

@DataClassName('PaymentRow')
@TableIndex(name: 'payments_order_idx', columns: {#orderId})
@TableIndex(
  name: 'payments_txref_idx',
  columns: {#businessId, #transactionRef},
)
class Payments extends Table with SyncedColumns, BusinessScoped {
  TextColumn get orderId => text()();
  TextColumn get customerId => text().nullable()();
  IntColumn get amount => integer()();
  TextColumn get method =>
      text().map(const DbEnumConverter(PaymentMethod.values))();
  TextColumn get kind =>
      text().map(const DbEnumConverter(PaymentKind.values))();
  TextColumn get transactionRef => text().nullable()();

  /// [normalizeTransactionRef] of [transactionRef], computed by SQLite
  /// (virtual, never written or synced); unique per business (PSEC-01).
  TextColumn get transactionRefNorm => text().nullable().generatedAs(
    const CustomExpression<String>(transactionRefNormSqlite),
  )();
  DateTimeColumn get paidAt => dateTime()();
  TextColumn get proofPath => text().nullable()();
  TextColumn get ocrText => text().nullable()();
  TextColumn get note => text().nullable()();
}

@DataClassName('MessageTemplateRow')
class MessageTemplates extends Table with SyncedColumns, BusinessScoped {
  TextColumn get kind =>
      text().map(const DbEnumConverter(TemplateKind.values))();

  /// `en`, `ur` or `ur_roman`.
  TextColumn get language => text()();
  TextColumn get title => text()();
  TextColumn get body => text().withLength(max: 2000)();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
}

@DataClassName('MessageLogRow')
class MessageLog extends Table with SyncedColumns, BusinessScoped {
  TextColumn get orderId => text().nullable()();
  TextColumn get customerId => text().nullable()();
  TextColumn get templateKind =>
      text().map(const DbEnumConverter(TemplateKind.values)).nullable()();
  DateTimeColumn get openedAt => dateTime()();
}

/// Expense log (V2-G-02). [date] is a Karachi calendar day.
@DataClassName('ExpenseRow')
@TableIndex(name: 'expenses_business_date_idx', columns: {#businessId, #date})
class Expenses extends Table with SyncedColumns, BusinessScoped {
  TextColumn get date => text().map(const DateOnlyConverter())();
  TextColumn get category =>
      text().map(const DbEnumConverter(ExpenseCategory.values))();
  IntColumn get amount => integer()();
  TextColumn get note => text().nullable()();
  TextColumn get receiptPath => text().nullable()();
}

/// Ingredients (V2-C-01).
@DataClassName('IngredientRow')
class Ingredients extends Table with SyncedColumns, BusinessScoped {
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get unit =>
      text().map(const DbEnumConverter(IngredientUnit.values))();
}

/// How much of an ingredient one unit of a product takes (V2-C-01), in the
/// ingredient's unit; [variantId] null = every variant.
@DataClassName('RecipeLineRow')
@TableIndex(name: 'recipe_lines_product_idx', columns: {#productId})
class RecipeLines extends Table with SyncedColumns, BusinessScoped {
  TextColumn get productId => text()();
  TextColumn get variantId => text().nullable()();
  TextColumn get ingredientId => text()();
  RealColumn get quantity => real()();
}
