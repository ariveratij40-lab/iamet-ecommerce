import type { CatalogListResponse, CatalogProduct } from '@ecom/shared';

const API_BASE = process.env.INTERNAL_API_URL ?? 'http://127.0.0.1:4000';

/** Respaldo local: solo se usa si la API no responde, y se marca como "muestra". */
const FALLBACK: CatalogProduct[] = [
  {
    sku: 'LAP-I9-126',
    name: 'Laptop profesional Core i9 128 GB RAM 2 TB SSD',
    brand: 'Demo Distribuidora',
    category: 'Laptops',
    description: 'Estación móvil para diseño y virtualización (datos de muestra).',
    cpu: 'i9',
    ramGb: 128,
    priceCents: 6_032_000,
    priceLabel: '$60,320.00',
    warehouses: [
      { warehouseCode: 'TJ-01', warehouseName: 'Demo Tijuana', city: 'Tijuana', state: 'BC', available: 4 },
    ],
  },
];

export async function fetchProducts(q?: string): Promise<CatalogListResponse> {
  try {
    const query = q ? `?q=${encodeURIComponent(q)}` : '';
    const res = await fetch(`${API_BASE}/api/catalog/products${query}`, { cache: 'no-store' });
    if (!res.ok) throw new Error(`API ${res.status}`);
    const data = (await res.json()) as { items: CatalogProduct[] };
    return { items: data.items, source: 'api' };
  } catch {
    const text = q?.trim().toLowerCase();
    const items = text
      ? FALLBACK.filter((product) => product.name.toLowerCase().includes(text))
      : FALLBACK;
    return { items, source: 'muestra' };
  }
}

export async function fetchProduct(sku: string): Promise<CatalogProduct | null> {
  try {
    const res = await fetch(`${API_BASE}/api/catalog/products/${encodeURIComponent(sku)}`, {
      cache: 'no-store',
    });
    if (!res.ok) return null;
    return (await res.json()) as CatalogProduct;
  } catch {
    return FALLBACK.find((product) => product.sku === sku.toUpperCase()) ?? null;
  }
}
