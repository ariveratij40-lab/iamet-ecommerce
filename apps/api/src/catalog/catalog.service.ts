import { Injectable } from '@nestjs/common';
import { formatMXN } from '@ecom/shared';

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
  cpu?: string;
  ramGb?: number;
  priceCents: number;
  priceLabel: string;
  warehouses: WarehouseStock[];
}

/**
 * Catálogo de ejemplo para el andamiaje. En F2 se sustituye por consultas a
 * PostgreSQL (productos + stock_levels por almacén de cada distribuidor).
 */
const PRODUCTS: CatalogProduct[] = [
  {
    sku: 'LAP-I9-126',
    name: 'Laptop profesional Core i9 128 GB RAM 2 TB SSD',
    brand: 'Demo Distribuidora',
    category: 'Laptops',
    cpu: 'i9',
    ramGb: 128,
    priceCents: 6_032_000,
    priceLabel: formatMXN(6_032_000),
    warehouses: [
      { warehouseCode: 'TJ-01', warehouseName: 'Demo Tijuana', city: 'Tijuana', state: 'BC', available: 4 },
      { warehouseCode: 'BJ-01', warehouseName: 'Tecnología del Bajío', city: 'León', state: 'GT', available: 1 },
    ],
  },
  {
    sku: 'LAP-I7-32',
    name: 'Laptop empresarial Core i7 32 GB RAM 1 TB SSD',
    brand: 'Demo Distribuidora',
    category: 'Laptops',
    cpu: 'i7',
    ramGb: 32,
    priceCents: 3_450_000,
    priceLabel: formatMXN(3_450_000),
    warehouses: [
      { warehouseCode: 'CDMX-02', warehouseName: 'Demo CDMX Sur', city: 'Ciudad de México', state: 'CDMX', available: 7 },
    ],
  },
  {
    sku: 'UPS-1500',
    name: 'UPS 1500 VA regulador',
    brand: 'Demo Distribuidora',
    category: 'Energía',
    priceCents: 289_000,
    priceLabel: formatMXN(289_000),
    warehouses: [
      { warehouseCode: 'TJ-01', warehouseName: 'Demo Tijuana', city: 'Tijuana', state: 'BC', available: 12 },
    ],
  },
];

@Injectable()
export class CatalogService {
  search(query?: string, brand?: string): CatalogProduct[] {
    const text = query?.trim().toLowerCase() ?? '';
    const brandFilter = brand?.trim().toLowerCase();
    return PRODUCTS.filter((product) => {
      const matchesText =
        text.length === 0 ||
        [product.name, product.sku, product.cpu, product.brand, product.category]
          .filter(Boolean)
          .some((field) => String(field).toLowerCase().includes(text));
      const matchesBrand = !brandFilter || product.brand.toLowerCase() === brandFilter;
      return matchesText && matchesBrand;
    });
  }

  findAvailable(sku: string): CatalogProduct | undefined {
    return PRODUCTS.find((product) => product.sku === sku);
  }
}
