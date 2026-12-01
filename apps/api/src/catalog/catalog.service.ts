import { Injectable } from '@nestjs/common';
import { formatMXN, type CatalogProduct, type WarehouseStock } from '@ecom/shared';

export type { CatalogProduct, WarehouseStock };

type ProductSeed = Omit<CatalogProduct, 'priceLabel'>;

/**
 * Catálogo de ejemplo para F1. En F2 se sustituye por consultas a
 * PostgreSQL (productos + stock_levels por almacén de cada distribuidor).
 */
const SEED: ProductSeed[] = [
  {
    sku: 'LAP-I9-126',
    name: 'Laptop profesional Core i9 128 GB RAM 2 TB SSD',
    brand: 'Demo Distribuidora',
    category: 'Laptops',
    description:
      'Estación móvil para diseño y virtualización: Core i9, 128 GB de RAM y SSD NVMe de 2 TB. Garantía de 3 años con soporte en sitio.',
    cpu: 'i9',
    ramGb: 128,
    priceCents: 6_032_000,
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
    description:
      'Equipo estándar para oficina y trabajo híbrido: Core i7, 32 GB de RAM, pantalla de 14 pulgadas y lector de huella.',
    cpu: 'i7',
    ramGb: 32,
    priceCents: 3_450_000,
    warehouses: [
      { warehouseCode: 'CDMX-02', warehouseName: 'Demo CDMX Sur', city: 'Ciudad de México', state: 'CDMX', available: 7 },
      { warehouseCode: 'TJ-01', warehouseName: 'Demo Tijuana', city: 'Tijuana', state: 'BC', available: 2 },
    ],
  },
  {
    sku: 'UPS-1500',
    name: 'UPS 1500 VA regulador de voltaje',
    brand: 'Demo Distribuidora',
    category: 'Energía',
    description:
      'Respaldo de energía para equipos críticos: 1500 VA, 8 contactos NEMA 5-15R y protección contra picos.',
    priceCents: 289_000,
    warehouses: [
      { warehouseCode: 'TJ-01', warehouseName: 'Demo Tijuana', city: 'Tijuana', state: 'BC', available: 12 },
    ],
  },
  {
    sku: 'AV-ENDPOINT',
    name: 'Antivirus empresarial · 1 año · 10 equipos',
    brand: 'Demo Software',
    category: 'Software',
    description:
      'Protección de endpoints con consola central, control de dispositivos y reportes de cumplimiento.',
    priceCents: 189_000,
    warehouses: [
      { warehouseCode: 'CDMX-02', warehouseName: 'Demo CDMX Sur', city: 'Ciudad de México', state: 'CDMX', available: 40 },
    ],
  },
  {
    sku: 'OFF-365-BIZ',
    name: 'Microsoft 365 Empresas · licencia anual',
    brand: 'Demo Software',
    category: 'Software',
    description:
      'Correo corporativo, Office de escritorio y Teams para cada usuario. Activación por correo en 24 horas.',
    priceCents: 129_000,
    warehouses: [
      { warehouseCode: 'BJ-01', warehouseName: 'Tecnología del Bajío', city: 'León', state: 'GT', available: 30 },
    ],
  },
  {
    sku: 'MOC-DELL-15',
    name: 'Mochila ejecutiva para laptop de 15.6"',
    brand: 'Demo Accesorios',
    category: 'Accesorios',
    description: 'Mochila acolchada con compartimento para laptop, puerto USB y bolsillo antirrobo.',
    priceCents: 89_900,
    warehouses: [
      { warehouseCode: 'TJ-01', warehouseName: 'Demo Tijuana', city: 'Tijuana', state: 'BC', available: 25 },
      { warehouseCode: 'CDMX-02', warehouseName: 'Demo CDMX Sur', city: 'Ciudad de México', state: 'CDMX', available: 6 },
    ],
  },
];

const PRODUCTS: CatalogProduct[] = SEED.map((product) => ({
  ...product,
  priceLabel: formatMXN(product.priceCents),
}));

@Injectable()
export class CatalogService {
  search(query?: string, brand?: string): CatalogProduct[] {
    const text = query?.trim().toLowerCase() ?? '';
    const brandFilter = brand?.trim().toLowerCase();
    return PRODUCTS.filter((product) => {
      const matchesText =
        text.length === 0 ||
        [product.name, product.sku, product.cpu, product.brand, product.category, product.description]
          .filter(Boolean)
          .some((field) => String(field).toLowerCase().includes(text));
      const matchesBrand = !brandFilter || product.brand.toLowerCase() === brandFilter;
      return matchesText && matchesBrand;
    });
  }

  findBySku(sku: string): CatalogProduct | undefined {
    return PRODUCTS.find((product) => product.sku === sku.toUpperCase());
  }
}
