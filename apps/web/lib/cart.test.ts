import { describe, expect, it } from 'vitest';
import { addItem, cartTotals, parseCart, removeItem, setQuantity, type CartItem } from './cart';

const laptop: Omit<CartItem, 'quantity'> = {
  sku: 'LAP-I9-126',
  name: 'Laptop Core i9',
  unitPriceCents: 6_032_000,
  warehouseCode: 'TJ-01',
  warehouseName: 'Demo Tijuana',
};

describe('carrito', () => {
  it('agrega una línea nueva', () => {
    const cart = addItem([], { ...laptop, quantity: 2 });
    expect(cart).toHaveLength(1);
    expect(cartTotals(cart)).toEqual({ units: 2, subtotalCents: 12_064_000 });
  });

  it('acumula cantidades del mismo SKU', () => {
    const cart = addItem(addItem([], laptop), { ...laptop, quantity: 3 });
    expect(cart[0]?.quantity).toBe(4);
  });

  it('quita una línea y recalcula', () => {
    const cart = removeItem(addItem([], laptop), 'LAP-I9-126');
    expect(cartTotals(cart)).toEqual({ units: 0, subtotalCents: 0 });
  });

  it('cantidad cero elimina la línea', () => {
    const cart = setQuantity(addItem([], laptop), 'LAP-I9-126', 0);
    expect(cart).toHaveLength(0);
  });

  it('descarta carritos corruptos o incompletos', () => {
    expect(parseCart('no-json')).toEqual([]);
    expect(parseCart(JSON.stringify([{ sku: 'X' }]))).toEqual([]);
    expect(parseCart(JSON.stringify([{ ...laptop, quantity: 1 }]))).toHaveLength(1);
  });
});
