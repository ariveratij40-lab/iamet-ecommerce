import { describe, expect, it } from 'vitest';
import {
  POINTS_RULES,
  maxRedeemablePoints,
  pointsEarnedByInvoice,
  pointsToApply,
  pointsValueCents,
} from './points';

describe('puntos', () => {
  it('acredita 2 % del valor de la factura (1 punto = 1 peso)', () => {
    expect(pointsEarnedByInvoice(1_000_00)).toBe(20);
    expect(pointsEarnedByInvoice(60_320_00)).toBe(1206);
  });

  it('redondea hacia abajo para no regalar puntos', () => {
    expect(pointsEarnedByInvoice(49_99)).toBe(0);
    expect(pointsEarnedByInvoice(50_00)).toBe(1);
  });

  it('convierte puntos a centavos con la equivalencia 1,000 puntos = $1,000', () => {
    expect(POINTS_RULES.centsPerPoint).toBe(100);
    expect(pointsValueCents(1_000)).toBe(100_000);
  });

  it('limita el canje al 30 % del subtotal', () => {
    expect(maxRedeemablePoints(100_000)).toBe(300);
    expect(pointsToApply(5_000, 10_000, 100_000)).toBe(300);
  });

  it('nunca aplica más puntos de los disponibles', () => {
    expect(pointsToApply(500, 120, 1_000_000)).toBe(120);
    expect(pointsToApply(-10, 120, 1_000_000)).toBe(0);
  });
});
