import { z } from 'zod';
import { deliveryDestinationSchema } from './delivery';

/**
 * Tres vías de pago del checkout v1.1:
 * - points_credit: puntos + línea de crédito (30 días).
 * - points_online: puntos + cobro en línea.
 * - online: cobro en línea sin crédito.
 * Nunca se combinan crédito y cobro en línea en la misma orden.
 */
export const CHECKOUT_METHODS = ['points_credit', 'points_online', 'online'] as const;
export type CheckoutMethod = (typeof CHECKOUT_METHODS)[number];

export const checkoutItemSchema = z.object({
  sku: z.string().trim().min(1).max(64),
  quantity: z.number().int().positive().max(999),
  unitPriceCents: z.number().int().nonnegative(),
});
export type CheckoutItem = z.infer<typeof checkoutItemSchema>;

export const checkoutQuoteSchema = z
  .object({
    method: z.enum(CHECKOUT_METHODS),
    items: z.array(checkoutItemSchema).min(1).max(200),
    pointsRequested: z.number().int().nonnegative().default(0),
    /**
     * Saldo de puntos del cliente. En F1 lo envía el storefront como dato de
     * prueba; en F2 se toma del perfil autenticado y se ignora el del cliente.
     */
    availablePoints: z.number().int().nonnegative().default(0),
    deliveries: z.array(deliveryDestinationSchema).min(1).max(20),
  })
  .superRefine((value, ctx) => {
    if (value.method !== 'online' && value.pointsRequested <= 0) {
      ctx.addIssue({
        code: 'custom',
        path: ['pointsRequested'],
        message: 'Los métodos con puntos requieren al menos un punto a canjear',
      });
    }
    if (value.method === 'online' && value.pointsRequested > 0) {
      ctx.addIssue({
        code: 'custom',
        path: ['pointsRequested'],
        message: 'El pago en línea sin crédito no combina puntos',
      });
    }
  });

export type CheckoutQuoteInput = z.infer<typeof checkoutQuoteSchema>;
