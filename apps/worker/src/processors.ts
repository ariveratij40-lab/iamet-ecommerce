import { pointsEarnedByInvoice } from '@ecom/shared';

export interface PointsJobData {
  invoiceId: string;
  invoiceCents: number;
}

/** Acredita puntos cuando llega una factura pagada. */
export function processInvoicePaid(data: PointsJobData): { invoiceId: string; points: number } {
  return {
    invoiceId: data.invoiceId,
    points: pointsEarnedByInvoice(data.invoiceCents),
  };
}

export const QUEUE_NAMES = {
  invoices: 'ecom-invoices',
  catalog: 'ecom-catalog',
  reports: 'ecom-reports',
} as const;
