import { describe, expect, it } from 'vitest';
import { parseRedisUrl } from './connection';
import { processInvoicePaid } from './processors';

describe('worker', () => {
  it('interpreta REDIS_URL del compose', () => {
    expect(parseRedisUrl('redis://ecom_redis_staging:6379')).toMatchObject({
      host: 'ecom_redis_staging',
      port: 6379,
      db: 0,
    });
  });

  it('usa valores seguros si REDIS_URL falta', () => {
    expect(parseRedisUrl(undefined)).toMatchObject({ host: '127.0.0.1', port: 6379 });
  });

  it('acredita puntos al procesar una factura pagada', () => {
    expect(processInvoicePaid({ invoiceId: 'FAC-1', invoiceCents: 1_000_00 })).toEqual({
      invoiceId: 'FAC-1',
      points: 20,
    });
  });
});
