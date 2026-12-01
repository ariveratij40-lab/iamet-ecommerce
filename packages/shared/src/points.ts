import type { Cents } from './money';

/**
 * Reglas vigentes de la arquitectura v1.1:
 * - 2 % del valor de la factura pagada se convierte en puntos (1 punto = $1).
 * - Vigencia de 12 meses.
 * - El canje no puede superar 30 % del subtotal del carrito.
 * - 1,000 puntos = $1,000 (100 centavos por punto).
 */
export const POINTS_RULES = {
  earnRate: 0.02,
  validityMonths: 12,
  redeemCapRatio: 0.3,
  centsPerPoint: 100,
} as const;

export function pointsEarnedByInvoice(invoiceCents: Cents): number {
  const pesos = invoiceCents / 100;
  return Math.floor(pesos * POINTS_RULES.earnRate);
}

export function pointsValueCents(points: number): Cents {
  return Math.floor(points) * POINTS_RULES.centsPerPoint;
}

export function maxRedeemablePoints(subtotalCents: Cents): number {
  const capCents = subtotalCents * POINTS_RULES.redeemCapRatio;
  return Math.floor(capCents / POINTS_RULES.centsPerPoint);
}

/**
 * Devuelve cuántos puntos se aplican realmente: nunca más de los disponibles
 * ni más del tope de canje sobre el subtotal.
 */
export function pointsToApply(
  requestedPoints: number,
  availablePoints: number,
  subtotalCents: Cents,
): number {
  const safeRequested = Math.max(0, Math.floor(requestedPoints));
  const safeAvailable = Math.max(0, Math.floor(availablePoints));
  return Math.min(safeRequested, safeAvailable, maxRedeemablePoints(subtotalCents));
}
