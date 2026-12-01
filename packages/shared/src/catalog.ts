/** Existencias de un producto en el almacén de un distribuidor. */
export interface WarehouseStock {
  warehouseCode: string;
  warehouseName: string;
  city: string;
  state: string;
  available: number;
}

export interface CatalogProduct {
  sku: string;
  name: string;
  brand: string;
  category: string;
  description: string;
  cpu?: string;
  ramGb?: number;
  priceCents: number;
  priceLabel: string;
  warehouses: WarehouseStock[];
}

export interface CatalogListResponse {
  items: CatalogProduct[];
  /** api = consultado en la API; muestra = respaldo local cuando la API no responde. */
  source: 'api' | 'muestra';
}

export function totalStock(product: CatalogProduct): number {
  return product.warehouses.reduce((sum, warehouse) => sum + warehouse.available, 0);
}
