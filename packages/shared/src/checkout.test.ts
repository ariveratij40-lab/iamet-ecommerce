import { describe, expect, it } from 'vitest';
import { checkoutQuoteSchema } from './checkout';

const destination = {
  recipient: 'Almacén Tijuana',
  street: 'Av. Revolución 123',
  city: 'Tijuana',
  state: 'bc',
  postalCode: '22000',
};

const items = [{ sku: 'LAP-I9-126', quantity: 1, unitPriceCents: 6_032_000 }];

describe('checkout', () => {
  it('acepta puntos + crédito', () => {
    const result = checkoutQuoteSchema.parse({
      method: 'points_credit',
      items,
      pointsRequested: 100,
      deliveries: [destination],
    });
    expect(result.deliveries[0]?.state).toBe('BC');
  });

  it('exige puntos cuando el método los incluye', () => {
    const result = checkoutQuoteSchema.safeParse({
      method: 'points_online',
      items,
      pointsRequested: 0,
      deliveries: [destination],
    });
    expect(result.success).toBe(false);
  });

  it('rechaza puntos en el pago en línea sin crédito', () => {
    const result = checkoutQuoteSchema.safeParse({
      method: 'online',
      items,
      pointsRequested: 10,
      deliveries: [destination],
    });
    expect(result.success).toBe(false);
  });

  it('exige al menos un destino de entrega válido', () => {
    const result = checkoutQuoteSchema.safeParse({
      method: 'online',
      items,
      pointsRequested: 0,
      deliveries: [{ ...destination, postalCode: '123' }],
    });
    expect(result.success).toBe(false);
  });
});
