import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/mappers/wire_base.dart';
import 'package:parchi/core/models/business.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/sync/wire.dart';

extension BusinessRowMapper on BusinessRow {
  Business toDomain() => Business(
    id: id,
    name: name,
    type: type,
    ownerName: ownerName,
    whatsappPhone: whatsappPhone,
    currency: currency,
    timezone: timezone,
    defaultDeliveryChargePaisa: defaultDeliveryCharge,
    settings: settings,
    aiDailyQuota: aiDailyQuota,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );
}

extension BusinessMapper on Business {
  BusinessRow toRow() => BusinessRow(
    id: id,
    name: name,
    type: type,
    ownerName: ownerName,
    whatsappPhone: whatsappPhone,
    currency: currency,
    timezone: timezone,
    defaultDeliveryCharge: defaultDeliveryChargePaisa,
    settings: settings,
    aiDailyQuota: aiDailyQuota,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );

  WireRow toWire() => {
    ...baseToWire(this, scoped: false),
    'name': name,
    'type': type.dbValue,
    'owner_name': ownerName,
    'whatsapp_phone': whatsappPhone,
    'currency': currency,
    'timezone': timezone,
    'default_delivery_charge': paisaToWire(defaultDeliveryChargePaisa),
    'settings': settings,
    // ai_daily_quota is server-controlled: read, never pushed.
  };
}

Business businessFromWire(WireRow j) => Business(
  id: j.str('id'),
  name: j.str('name'),
  type: dbEnumFrom(BusinessType.values, j.str('type')),
  ownerName: j.strOrNull('owner_name'),
  whatsappPhone: j.strOrNull('whatsapp_phone'),
  currency: j.strOrNull('currency') ?? 'PKR',
  timezone: j.strOrNull('timezone') ?? 'Asia/Karachi',
  defaultDeliveryChargePaisa: j.paisa('default_delivery_charge'),
  settings: (j['settings'] as Map<String, Object?>?) ?? const {},
  aiDailyQuota: (j['ai_daily_quota'] as num?)?.toInt() ?? 60,
  createdAt: j.ts('created_at'),
  updatedAt: j.ts('updated_at'),
  serverUpdatedAt: j.tsOrNull('server_updated_at'),
  deletedAt: j.tsOrNull('deleted_at'),
);
