import 'package:parchi/core/models/business.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/core/models/customer.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/expense.dart';
import 'package:parchi/core/models/messaging.dart';
import 'package:parchi/core/models/order.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/core/models/recipe.dart';

const bizId = '01900000-0000-7000-8000-000000000001';
final t0 = DateTime.utc(2026, 10, 17, 9, 30, 12, 345);
final t1 = DateTime.utc(2026, 10, 17, 10, 0, 0, 1);

/// Every optional field filled.
Business fullBusiness() => Business(
  id: bizId,
  name: 'Sweet Tooth Bakes',
  type: BusinessType.bakery,
  ownerName: 'Sana',
  whatsappPhone: '+923001234567',
  defaultDeliveryChargePaisa: 25000,
  settings: const {'locale': 'ur', 'prepIncludesNew': true},
  aiDailyQuota: 40,
  createdAt: t0,
  updatedAt: t1,
  serverUpdatedAt: t1,
  deletedAt: t1,
);

Product fullProduct() => Product(
  id: 'p1',
  businessId: bizId,
  name: 'Chocolate cake',
  nameUr: 'چاکلیٹ کیک',
  description: 'Fudge',
  unit: ProductUnit.custom,
  unitLabel: 'tin',
  basePricePaisa: 320050,
  aliases: const ['choc cake', 'chocolate'],
  dailyCapacity: 4.5,
  isActive: false,
  sortOrder: 3,
  createdAt: t0,
  updatedAt: t1,
  serverUpdatedAt: t1,
  deletedAt: t1,
);

ProductVariant fullVariant() => ProductVariant(
  id: 'v1',
  businessId: bizId,
  productId: 'p1',
  name: '2 lb',
  pricePaisa: 480000,
  isActive: false,
  sortOrder: 1,
  createdAt: t0,
  updatedAt: t1,
  serverUpdatedAt: t1,
  deletedAt: t1,
);

Customer fullCustomer() => Customer(
  id: 'c1',
  businessId: bizId,
  name: 'Ayesha Khan',
  phone: '+923001234567',
  notes: 'Gate 2',
  createdAt: t0,
  updatedAt: t1,
  serverUpdatedAt: t1,
  deletedAt: t1,
);

CustomerAddress fullAddress() => CustomerAddress(
  id: 'a1',
  businessId: bizId,
  customerId: 'c1',
  label: 'Home',
  addressText: 'House 12, Street 4',
  area: 'DHA Phase 5',
  mapsUrl: 'https://maps.example/x',
  isDefault: true,
  createdAt: t0,
  updatedAt: t1,
  serverUpdatedAt: t1,
  deletedAt: t1,
);

Order fullOrder() => Order(
  id: 'o1',
  businessId: bizId,
  orderNumber: 1024,
  customerId: 'c1',
  status: OrderStatus.outForDelivery,
  source: OrderSource.whatsappVoice,
  deliveryType: DeliveryType.pickup,
  deliveryDate: DateTime.utc(2026, 10, 18),
  windowStart: 16 * 60,
  windowEnd: 18 * 60 + 30,
  addressText: 'House 12',
  mapsUrl: 'https://maps.example/y',
  deliveryChargePaisa: 25000,
  discountPaisa: 10050,
  subtotalPaisa: 480000,
  totalPaisa: 494950,
  notes: 'No nuts',
  rawMessage: 'Saturday ko chahiye',
  parseJobId: 'job-1',
  cancelledReason: 'n/a',
  confirmedAt: t0,
  deliveredAt: t1,
  paymentStatus: PaymentStatus.partial,
  createdAt: t0,
  updatedAt: t1,
  serverUpdatedAt: t1,
  deletedAt: t1,
);

OrderItem fullItem() => OrderItem(
  id: 'i1',
  businessId: bizId,
  orderId: 'o1',
  productId: 'p1',
  variantId: 'v1',
  itemName: 'Chocolate cake',
  variantName: '2 lb',
  quantity: 1.5,
  unitPricePaisa: 320000,
  lineTotalPaisa: 480000,
  customNote: 'Write "Happy birthday"',
  sortOrder: 2,
  createdAt: t0,
  updatedAt: t1,
  serverUpdatedAt: t1,
  deletedAt: t1,
);

Payment fullPayment() => Payment(
  id: 'pay1',
  businessId: bizId,
  orderId: 'o1',
  customerId: 'c1',
  amountPaisa: 200050,
  method: PaymentMethod.bankTransfer,
  kind: PaymentKind.finalPayment,
  transactionRef: 'TX123',
  paidAt: t0,
  proofPath: '$bizId/pay1.jpg',
  ocrText: 'Rs 2,000.50',
  note: 'Advance',
  createdAt: t0,
  updatedAt: t1,
  serverUpdatedAt: t1,
  deletedAt: t1,
);

MessageTemplate fullTemplate() => MessageTemplate(
  id: 't1',
  businessId: bizId,
  kind: TemplateKind.askMissingInfo,
  language: 'ur_roman',
  title: 'Ask address',
  body: 'Address bhej dein?',
  isDefault: true,
  createdAt: t0,
  updatedAt: t1,
  serverUpdatedAt: t1,
  deletedAt: t1,
);

MessageLogEntry fullLog() => MessageLogEntry(
  id: 'l1',
  businessId: bizId,
  orderId: 'o1',
  customerId: 'c1',
  templateKind: TemplateKind.thankYou,
  openedAt: t0,
  createdAt: t0,
  updatedAt: t1,
  serverUpdatedAt: t1,
  deletedAt: t1,
);

Expense fullExpense() => Expense(
  id: 'e1',
  businessId: bizId,
  date: DateTime.utc(2026, 10, 17),
  category: ExpenseCategory.packaging,
  amountPaisa: 125050,
  note: 'Cake boxes',
  receiptPath: '$bizId/e1.jpg',
  createdAt: t0,
  updatedAt: t1,
  serverUpdatedAt: t1,
  deletedAt: t1,
);

Ingredient fullIngredient() => Ingredient(
  id: 'i1',
  businessId: bizId,
  name: 'Flour',
  unit: IngredientUnit.kg,
  createdAt: t0,
  updatedAt: t1,
  serverUpdatedAt: t1,
  deletedAt: t1,
);

RecipeLine fullRecipeLine() => RecipeLine(
  id: 'r1',
  businessId: bizId,
  productId: 'p1',
  variantId: 'v1',
  ingredientId: 'i1',
  quantity: 0.25,
  createdAt: t0,
  updatedAt: t1,
  serverUpdatedAt: t1,
  deletedAt: t1,
);

/// Only required fields; every optional is null/default.
Order minimalOrder() => Order(
  id: 'o2',
  businessId: bizId,
  orderNumber: 1,
  source: OrderSource.manual,
  createdAt: t0,
  updatedAt: t0,
);
