import 'package:parchi/core/db/app_database.dart';
import 'package:parchi/core/db/mappers/wire_base.dart';
import 'package:parchi/core/models/catalog.dart';
import 'package:parchi/core/models/enums.dart';
import 'package:parchi/core/sync/wire.dart';

extension ProductRowMapper on ProductRow {
  Product toDomain() => Product(
    id: id,
    businessId: businessId,
    name: name,
    nameUr: nameUr,
    description: description,
    unit: unit,
    unitLabel: unitLabel,
    basePricePaisa: basePrice,
    aliases: aliases,
    dailyCapacity: dailyCapacity,
    imagePath: imagePath,
    isPublic: isPublic,
    publicImagePath: publicImagePath,
    isActive: isActive,
    sortOrder: sortOrder,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );
}

extension ProductMapper on Product {
  ProductRow toRow() => ProductRow(
    id: id,
    businessId: businessId,
    name: name,
    nameUr: nameUr,
    description: description,
    unit: unit,
    unitLabel: unitLabel,
    basePrice: basePricePaisa,
    aliases: aliases,
    dailyCapacity: dailyCapacity,
    imagePath: imagePath,
    isPublic: isPublic,
    publicImagePath: publicImagePath,
    isActive: isActive,
    sortOrder: sortOrder,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );

  WireRow toWire() => {
    ...baseToWire(this),
    'name': name,
    'name_ur': nameUr,
    'description': description,
    'unit': unit.dbValue,
    'unit_label': unitLabel,
    'base_price': paisaToWire(basePricePaisa),
    'aliases': aliases,
    'daily_capacity': dailyCapacity == null
        ? null
        : quantityToWire(dailyCapacity!),
    // image_path is local-only in MVP (photos are not uploaded).
    'is_active': isActive,
    'sort_order': sortOrder,
    'is_public': isPublic,
    'public_image_path': publicImagePath,
  };
}

Product productFromWire(WireRow j, {String? localImagePath}) => Product(
  id: j.str('id'),
  businessId: j.str('business_id'),
  name: j.str('name'),
  nameUr: j.strOrNull('name_ur'),
  description: j.strOrNull('description'),
  unit: dbEnumFrom(ProductUnit.values, j.str('unit')),
  unitLabel: j.strOrNull('unit_label'),
  basePricePaisa: j.paisa('base_price'),
  aliases: (j['aliases'] as List<Object?>? ?? const []).cast<String>(),
  dailyCapacity: j['daily_capacity'] == null
      ? null
      : quantityFromWire(j['daily_capacity']),
  imagePath: localImagePath,
  isActive: j.boolean('is_active'),
  isPublic: j['is_public'] as bool? ?? false,
  publicImagePath: j.strOrNull('public_image_path'),
  sortOrder: j.integer('sort_order'),
  createdAt: j.ts('created_at'),
  updatedAt: j.ts('updated_at'),
  serverUpdatedAt: j.tsOrNull('server_updated_at'),
  deletedAt: j.tsOrNull('deleted_at'),
);

extension ProductVariantRowMapper on ProductVariantRow {
  ProductVariant toDomain() => ProductVariant(
    id: id,
    businessId: businessId,
    productId: productId,
    name: name,
    pricePaisa: price,
    isActive: isActive,
    sortOrder: sortOrder,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );
}

extension ProductVariantMapper on ProductVariant {
  ProductVariantRow toRow() => ProductVariantRow(
    id: id,
    businessId: businessId,
    productId: productId,
    name: name,
    price: pricePaisa,
    isActive: isActive,
    sortOrder: sortOrder,
    createdAt: createdAt,
    updatedAt: updatedAt,
    serverUpdatedAt: serverUpdatedAt,
    deletedAt: deletedAt,
  );

  WireRow toWire() => {
    ...baseToWire(this),
    'product_id': productId,
    'name': name,
    'price': paisaToWire(pricePaisa),
    'is_active': isActive,
    'sort_order': sortOrder,
  };
}

ProductVariant productVariantFromWire(WireRow j) => ProductVariant(
  id: j.str('id'),
  businessId: j.str('business_id'),
  productId: j.str('product_id'),
  name: j.str('name'),
  pricePaisa: j.paisa('price'),
  isActive: j.boolean('is_active'),
  sortOrder: j.integer('sort_order'),
  createdAt: j.ts('created_at'),
  updatedAt: j.ts('updated_at'),
  serverUpdatedAt: j.tsOrNull('server_updated_at'),
  deletedAt: j.tsOrNull('deleted_at'),
);
