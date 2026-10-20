import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/mappers/wire_base.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/models/messaging.dart';
import 'package:parchi/core/models/payment.dart';
import 'package:parchi/core/sync/wire.dart';

extension PaymentRowMapper on PaymentRow {
  Payment toDomain() => Payment(
    id: id,
    businessId: businessId,
    orderId: orderId,
    customerId: customerId,
    amountPaisa: amount,
    method: method,
    kind: kind,
    transactionRef: transactionRef,
    paidAt: paidAt,
    proofPath: proofPath,
    ocrText: ocrText,
    note: note,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );
}

extension PaymentMapper on Payment {
  PaymentRow toRow() => PaymentRow(
    id: id,
    businessId: businessId,
    orderId: orderId,
    customerId: customerId,
    amount: amountPaisa,
    method: method,
    kind: kind,
    transactionRef: transactionRef,
    paidAt: paidAt,
    proofPath: proofPath,
    ocrText: ocrText,
    note: note,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );

  WireRow toWire() => {
    ...baseToWire(this),
    'order_id': orderId,
    'customer_id': customerId,
    'amount': paisaToWire(amountPaisa),
    'method': method.dbValue,
    'kind': kind.dbValue,
    'transaction_ref': transactionRef,
    'paid_at': timestampToWire(paidAt),
    // A device path means "not uploaded yet": the server only ever
    // gets storage keys (SYNC-04).
    'proof_path': isLocalProofPath(proofPath) ? null : proofPath,
    'ocr_text': ocrText,
    'note': note,
  };
}

Payment paymentFromWire(WireRow j) => Payment(
  id: j.str('id'),
  businessId: j.str('business_id'),
  orderId: j.str('order_id'),
  customerId: j.strOrNull('customer_id'),
  amountPaisa: j.paisa('amount'),
  method: dbEnumFrom(PaymentMethod.values, j.str('method')),
  kind: dbEnumFrom(PaymentKind.values, j.str('kind')),
  transactionRef: j.strOrNull('transaction_ref'),
  paidAt: j.ts('paid_at'),
  proofPath: j.strOrNull('proof_path'),
  ocrText: j.strOrNull('ocr_text'),
  note: j.strOrNull('note'),
  createdAt: j.ts('created_at'),
  updatedAt: j.ts('updated_at'),
  serverUpdatedAt: j.tsOrNull('server_updated_at'),
  deletedAt: j.tsOrNull('deleted_at'),
);

extension MessageTemplateRowMapper on MessageTemplateRow {
  MessageTemplate toDomain() => MessageTemplate(
    id: id,
    businessId: businessId,
    kind: kind,
    language: language,
    title: title,
    body: body,
    isDefault: isDefault,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );
}

extension MessageTemplateMapper on MessageTemplate {
  MessageTemplateRow toRow() => MessageTemplateRow(
    id: id,
    businessId: businessId,
    kind: kind,
    language: language,
    title: title,
    body: body,
    isDefault: isDefault,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );

  WireRow toWire() => {
    ...baseToWire(this),
    'kind': kind.dbValue,
    'language': language,
    'title': title,
    'body': body,
    'is_default': isDefault,
  };
}

MessageTemplate messageTemplateFromWire(WireRow j) => MessageTemplate(
  id: j.str('id'),
  businessId: j.str('business_id'),
  kind: dbEnumFrom(TemplateKind.values, j.str('kind')),
  language: j.str('language'),
  title: j.str('title'),
  body: j.str('body'),
  isDefault: j.boolean('is_default'),
  createdAt: j.ts('created_at'),
  updatedAt: j.ts('updated_at'),
  serverUpdatedAt: j.tsOrNull('server_updated_at'),
  deletedAt: j.tsOrNull('deleted_at'),
);

extension MessageLogRowMapper on MessageLogRow {
  MessageLogEntry toDomain() => MessageLogEntry(
    id: id,
    businessId: businessId,
    orderId: orderId,
    customerId: customerId,
    templateKind: templateKind,
    openedAt: openedAt,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );
}

extension MessageLogEntryMapper on MessageLogEntry {
  MessageLogRow toRow() => MessageLogRow(
    id: id,
    businessId: businessId,
    orderId: orderId,
    customerId: customerId,
    templateKind: templateKind,
    openedAt: openedAt,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );

  WireRow toWire() => {
    ...baseToWire(this),
    'order_id': orderId,
    'customer_id': customerId,
    'template_kind': templateKind?.dbValue,
    'opened_at': timestampToWire(openedAt),
  };
}

MessageLogEntry messageLogFromWire(WireRow j) => MessageLogEntry(
  id: j.str('id'),
  businessId: j.str('business_id'),
  orderId: j.strOrNull('order_id'),
  customerId: j.strOrNull('customer_id'),
  templateKind: j['template_kind'] == null
      ? null
      : dbEnumFrom(TemplateKind.values, j.str('template_kind')),
  openedAt: j.ts('opened_at'),
  createdAt: j.ts('created_at'),
  updatedAt: j.ts('updated_at'),
  serverUpdatedAt: j.tsOrNull('server_updated_at'),
  deletedAt: j.tsOrNull('deleted_at'),
);
