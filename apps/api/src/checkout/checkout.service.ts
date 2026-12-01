import { Injectable } from '@nestjs/common';
import {
  pointsToApply,
  pointsValueCents,
  type CheckoutMethod,
  type CheckoutQuoteInput,
} from '@ecom/shared';

export interface CheckoutTotals {
  method: CheckoutMethod;
  subtotalCents: number;
  pointsRequested: number;
  pointsUsed: number;
  pointsDiscountCents: number;
  creditCents: number;
  onlineCents: number;
  payableCents: number;
}

@Injectable()
export class CheckoutService {
  /**
   * Calcula totales de una cotización de checkout sin persistir nada.
   * Las reglas (tope de 30 %, 1 punto = $1) viven en @ecom/shared.
   */
  quote(input: CheckoutQuoteInput, availablePoints: number): CheckoutTotals {
    const subtotalCents = input.items.reduce(
      (sum, item) => sum + item.unitPriceCents * item.quantity,
      0,
    );
    const pointsUsed =
      input.method === 'online'
        ? 0
        : pointsToApply(input.pointsRequested, availablePoints, subtotalCents);
    const pointsDiscountCents = pointsValueCents(pointsUsed);
    const netCents = Math.max(0, subtotalCents - pointsDiscountCents);

    return {
      method: input.method,
      subtotalCents,
      pointsRequested: input.pointsRequested,
      pointsUsed,
      pointsDiscountCents,
      creditCents: input.method === 'points_credit' ? netCents : 0,
      onlineCents: input.method === 'online' || input.method === 'points_online' ? netCents : 0,
      payableCents: netCents,
    };
  }
}
