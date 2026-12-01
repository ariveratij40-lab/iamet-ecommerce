import { describe, expect, it } from 'vitest';
import { checkoutQuoteSchema } from '@ecom/shared';
import { CheckoutService } from './checkout.service';

const service = new CheckoutService();

function buildQuote(overrides: Record<string, unknown>) {
  return checkoutQuoteSchema.parse({
    method: 'points_credit',
    pointsRequested: 100,
    deliveries: [
      {
        recipient: 'Sucursal Tijuana',
        street: 'Av. Revolución 123',
        city: 'Tijuana',
        state: 'BC',
        postalCode: '22000',
      },
    ],
    items: [
      { sku: 'LAP-I9-126', quantity: 4, unitPriceCents: 6_032_000 },
      { sku: 'UPS-1500', quantity: 1, unitPriceCents: 289_000 },
    ],
    ...overrides,
  });
}

describe('CheckoutService', () => {
  it('calcula subtotal con varias líneas', () => {
    const totals = service.quote(buildQuote({}), 1_000);
    expect(totals.subtotalCents).toBe(24_417_000);
  });

  it('puntos + crédito deja el resto como línea de crédito', () => {
    const totals = service.quote(buildQuote({ pointsRequested: 1_000 }), 5_000);
    expect(totals.pointsUsed).toBe(1_000);
    expect(totals.pointsDiscountCents).toBe(100_000);
    expect(totals.creditCents).toBe(24_317_000);
    expect(totals.onlineCents).toBe(0);
  });

  it('puntos + en línea cobra el remanente en pasarela', () => {
    const totals = service.quote(buildQuote({ method: 'points_online', pointsRequested: 500 }), 5_000);
    expect(totals.creditCents).toBe(0);
    expect(totals.onlineCents).toBe(24_367_000);
  });

  it('respeta el tope del 30 % del subtotal', () => {
    const totals = service.quote(buildQuote({ pointsRequested: 90_000 }), 90_000);
    expect(totals.pointsUsed).toBe(73_251);
  });

  it('pago en línea no aplica puntos', () => {
    const totals = service.quote(buildQuote({ method: 'online', pointsRequested: 0 }), 5_000);
    expect(totals.pointsUsed).toBe(0);
    expect(totals.onlineCents).toBe(24_417_000);
  });
});
