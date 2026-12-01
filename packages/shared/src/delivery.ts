import { z } from 'zod';

export const DELIVERY_STATUSES = [
  'pending',
  'picking',
  'packed',
  'shipped',
  'delivered',
  'cancelled',
] as const;
export type DeliveryStatus = (typeof DELIVERY_STATUSES)[number];

/** Una orden puede entregarse en varias direcciones de la república. */
export const deliveryDestinationSchema = z.object({
  recipient: z.string().trim().min(2).max(120),
  street: z.string().trim().min(3).max(200),
  city: z.string().trim().min(2).max(120),
  state: z
    .string()
    .trim()
    .length(2)
    .transform((s) => s.toUpperCase()),
  postalCode: z.string().regex(/^\d{5}$/, 'El código postal debe tener 5 dígitos'),
  notes: z.string().trim().max(500).optional(),
});
export type DeliveryDestination = z.infer<typeof deliveryDestinationSchema>;
