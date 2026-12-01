/**
 * Todo el dinero se maneja en centavos enteros para evitar errores de punto
 * flotante. 123456 = $1,234.56 MXN.
 */
export type Cents = number;

const mxn = new Intl.NumberFormat('es-MX', {
  style: 'currency',
  currency: 'MXN',
  minimumFractionDigits: 2,
});

export function formatMXN(cents: Cents): string {
  return mxn.format(cents / 100);
}

export function toCents(amountInPesos: number): Cents {
  return Math.round(amountInPesos * 100);
}

export function multiplyCents(unitPriceCents: Cents, quantity: number): Cents {
  return unitPriceCents * quantity;
}
