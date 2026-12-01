import { describe, expect, it } from 'vitest';
import { parseProductQuery } from './query-hints';

describe('parseProductQuery', () => {
  it('extrae CPU y RAM del ejemplo de la arquitectura', () => {
    expect(parseProductQuery('computadora core i9 con 126 gb en ram')).toEqual({
      text: 'computadora core i9 con 126 gb en ram',
      cpu: 'i9',
      ramGb: 126,
    });
  });

  it('acepta i7 con Gib', () => {
    expect(parseProductQuery('laptop i7 32 Gib')).toMatchObject({ cpu: 'i7', ramGb: 32 });
  });

  it('devuelve la frase limpia cuando no hay datos técnicos', () => {
    expect(parseProductQuery('  antivirus   para empresa ')).toEqual({
      text: 'antivirus para empresa',
    });
  });
});
