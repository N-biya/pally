import type { CompactProduct } from "./ai/prompt.ts";

/** A business's sellable catalog, loaded server-side (never from the app). */
export type BusinessCatalog = {
  businessType: string;
  products: CompactProduct[];
};

export interface CatalogStore {
  load(businessId: string): Promise<BusinessCatalog>;
}

type ProductRow = {
  id: string;
  name: string;
  name_ur: string | null;
  aliases: string[] | null;
  unit: string;
  sort_order: number;
};

type VariantRow = {
  id: string;
  product_id: string;
  name: string;
  price: number | string;
  sort_order: number;
};

/**
 * Compacts rows for the prompt: active, undeleted products in display
 * order, each with its active variants. Prices are rupees.
 */
export function compactCatalog(
  products: ProductRow[],
  variants: VariantRow[],
): CompactProduct[] {
  const byProduct = new Map<string, VariantRow[]>();
  for (const v of variants) {
    const list = byProduct.get(v.product_id) ?? [];
    list.push(v);
    byProduct.set(v.product_id, list);
  }
  return [...products]
    .sort((a, b) => a.sort_order - b.sort_order)
    .map((p) => ({
      id: p.id,
      name: p.name,
      name_ur: p.name_ur,
      aliases: p.aliases ?? [],
      unit: p.unit,
      variants: (byProduct.get(p.id) ?? [])
        .sort((a, b) => a.sort_order - b.sort_order)
        .map((v) => ({ id: v.id, name: v.name, price: Number(v.price) })),
    }));
}
