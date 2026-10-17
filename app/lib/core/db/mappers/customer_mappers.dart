import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/mappers/wire_base.dart';
import 'package:parchi/core/models/customer.dart';

extension CustomerRowMapper on CustomerRow {
  Customer toDomain() => Customer(
    id: id,
    businessId: businessId,
    name: name,
    phone: phone,
    notes: notes,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );
}

extension CustomerMapper on Customer {
  CustomerRow toRow() => CustomerRow(
    id: id,
    businessId: businessId,
    name: name,
    phone: phone,
    notes: notes,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );

  WireRow toWire() => {
    ...baseToWire(this),
    'name': name,
    'phone': phone,
    'notes': notes,
  };
}

Customer customerFromWire(WireRow j) => Customer(
  id: j.str('id'),
  businessId: j.str('business_id'),
  name: j.str('name'),
  phone: j.strOrNull('phone'),
  notes: j.strOrNull('notes'),
  createdAt: j.ts('created_at'),
  updatedAt: j.ts('updated_at'),
  serverUpdatedAt: j.tsOrNull('server_updated_at'),
  deletedAt: j.tsOrNull('deleted_at'),
);

extension CustomerAddressRowMapper on CustomerAddressRow {
  CustomerAddress toDomain() => CustomerAddress(
    id: id,
    businessId: businessId,
    customerId: customerId,
    label: label,
    addressText: addressText,
    area: area,
    mapsUrl: mapsUrl,
    isDefault: isDefault,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );
}

extension CustomerAddressMapper on CustomerAddress {
  CustomerAddressRow toRow() => CustomerAddressRow(
    id: id,
    businessId: businessId,
    customerId: customerId,
    label: label,
    addressText: addressText,
    area: area,
    mapsUrl: mapsUrl,
    isDefault: isDefault,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );

  WireRow toWire() => {
    ...baseToWire(this),
    'customer_id': customerId,
    'label': label,
    'address_text': addressText,
    'area': area,
    'maps_url': mapsUrl,
    'is_default': isDefault,
  };
}

CustomerAddress customerAddressFromWire(WireRow j) => CustomerAddress(
  id: j.str('id'),
  businessId: j.str('business_id'),
  customerId: j.str('customer_id'),
  label: j.strOrNull('label'),
  addressText: j.str('address_text'),
  area: j.strOrNull('area'),
  mapsUrl: j.strOrNull('maps_url'),
  isDefault: j.boolean('is_default'),
  createdAt: j.ts('created_at'),
  updatedAt: j.ts('updated_at'),
  serverUpdatedAt: j.tsOrNull('server_updated_at'),
  deletedAt: j.tsOrNull('deleted_at'),
);
