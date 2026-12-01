export interface CartItem {
  sku: string;
  name: string;
  unitPriceCents: number;
  quantity: number;
  warehouseCode: string;
  warehouseName: string;
}

export const CART_KEY = 'ecom-cart-v1';
export const MAX_LINES = 20;
export const MAX_QUANTITY = 99;

export function addItem(items: CartItem[], item: Omit<CartItem, 'quantity'> & { quantity?: number }): CartItem[] {
  const quantity = Math.min(MAX_QUANTITY, Math.max(1, Math.floor(item.quantity ?? 1)));
  const existing = items.find((line) => line.sku === item.sku);
  if (existing) {
    return items.map((line) =>
      line.sku === item.sku
        ? { ...line, quantity: Math.min(MAX_QUANTITY, line.quantity + quantity) }
        : line,
    );
  }
  if (items.length >= MAX_LINES) return items;
  return [...items, { ...item, quantity }];
}

export function removeItem(items: CartItem[], sku: string): CartItem[] {
  return items.filter((line) => line.sku !== sku);
}

export function setQuantity(items: CartItem[], sku: string, quantity: number): CartItem[] {
  const next = Math.floor(quantity);
  if (next <= 0) return removeItem(items, sku);
  return items.map((line) =>
    line.sku === sku ? { ...line, quantity: Math.min(MAX_QUANTITY, next) } : line,
  );
}

export function cartTotals(items: CartItem[]): {
  units: number;
  subtotalCents: number;
} {
  return items.reduce(
    (acc, line) => ({
      units: acc.units + line.quantity,
      subtotalCents: acc.subtotalCents + line.unitPriceCents * line.quantity,
    }),
    { units: 0, subtotalCents: 0 },
  );
}

/** Lee el carrito guardado en el navegador y descarta entradas corruptas. */
export function parseCart(raw: string | null): CartItem[] {
  if (!raw) return [];
  try {
    const parsed: unknown = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed.filter((line): line is CartItem => {
      if (typeof line !== 'object' || line === null) return false;
      const candidate = line as Partial<CartItem>;
      return (
        typeof candidate.sku === 'string' &&
        typeof candidate.name === 'string' &&
        typeof candidate.unitPriceCents === 'number' &&
        typeof candidate.quantity === 'number' &&
        candidate.quantity > 0
      );
    });
  } catch {
    return [];
  }
}
