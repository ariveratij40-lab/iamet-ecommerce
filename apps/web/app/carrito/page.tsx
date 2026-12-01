'use client';

import Link from 'next/link';
import { useEffect, useMemo, useState } from 'react';
import { formatMXN } from '@ecom/shared';
import {
  CART_KEY,
  cartTotals,
  parseCart,
  removeItem,
  setQuantity,
  type CartItem,
} from '../../lib/cart';

const DEMO_PROFILE = {
  name: 'Cliente Demo · Distribuidora del Norte',
  rfc: 'DEM010101ABC',
  points: 1_250,
  creditLimitCents: 25_000_000,
};

const DEMO_DESTINATION = {
  recipient: 'Almacén Demo',
  street: 'Av. Revolución 123',
  city: 'Tijuana',
  state: 'BC',
  postalCode: '22000',
};

const METHODS = [
  { value: 'points_credit', label: 'Puntos + crédito a 30 días' },
  { value: 'points_online', label: 'Puntos + pago en línea' },
  { value: 'online', label: 'Pago en línea sin crédito' },
] as const;

type Method = (typeof METHODS)[number]['value'];

interface QuoteTotals {
  method: Method;
  subtotalCents: number;
  pointsUsed: number;
  pointsDiscountCents: number;
  creditCents: number;
  onlineCents: number;
  payableCents: number;
}

export default function CartPage() {
  const [items, setItems] = useState<CartItem[]>([]);
  const [loaded, setLoaded] = useState(false);
  const [method, setMethod] = useState<Method>('points_credit');
  const [points, setPoints] = useState(100);
  const [quote, setQuote] = useState<QuoteTotals | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    setItems(parseCart(window.localStorage.getItem(CART_KEY)));
    setLoaded(true);
  }, []);

  useEffect(() => {
    if (!loaded) return;
    window.localStorage.setItem(CART_KEY, JSON.stringify(items));
    window.dispatchEvent(new Event('ecom-cart-updated'));
    setQuote(null);
  }, [items, loaded]);

  const totals = useMemo(() => cartTotals(items), [items]);

  const update = (sku: string, quantity: number) => {
    setItems((current) => setQuantity(current, sku, quantity));
  };

  const requestQuote = async () => {
    setLoading(true);
    setError(null);
    try {
      const response = await fetch('/api/checkout/quote', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({
          method,
          pointsRequested: method === 'online' ? 0 : points,
          availablePoints: DEMO_PROFILE.points,
          items: items.map((line) => ({
            sku: line.sku,
            quantity: line.quantity,
            unitPriceCents: line.unitPriceCents,
          })),
          deliveries: [DEMO_DESTINATION],
        }),
      });
      const payload = (await response.json()) as QuoteTotals & { message?: string };
      if (!response.ok) {
        throw new Error(payload.message ?? `La API respondió ${response.status}`);
      }
      setQuote(payload);
    } catch (caught) {
      setError(caught instanceof Error ? caught.message : 'No se pudo cotizar');
    } finally {
      setLoading(false);
    }
  };

  return (
    <main>
      <h1>Carrito</h1>
      <p className="muted">
        Los artículos se guardan en este navegador (localStorage) con datos de prueba. La
        cotización la calcula la API.
      </p>

      {items.length === 0 ? (
        <section className="card empty">
          <p>Tu carrito está vacío.</p>
          <Link className="cta" href="/">
            Ir al catálogo
          </Link>
        </section>
      ) : (
        <section className="cart-layout">
          <div className="card">
            <table className="table cart">
              <thead>
                <tr>
                  <th>Producto</th>
                  <th>Almacén</th>
                  <th>Precio</th>
                  <th>Cantidad</th>
                  <th>Importe</th>
                  <th />
                </tr>
              </thead>
              <tbody>
                {items.map((line) => (
                  <tr key={line.sku}>
                    <td>
                      <Link href={`/productos/${line.sku}`}>{line.name}</Link>
                      <span className="muted small"> · {line.sku}</span>
                    </td>
                    <td className="muted small">{line.warehouseName}</td>
                    <td>{formatMXN(line.unitPriceCents)}</td>
                    <td>
                      <div className="qty-row">
                        <button
                          type="button"
                          aria-label="Quitar una pieza"
                          onClick={() => update(line.sku, line.quantity - 1)}
                        >
                          −
                        </button>
                        <span>{line.quantity}</span>
                        <button
                          type="button"
                          aria-label="Agregar una pieza"
                          onClick={() => update(line.sku, line.quantity + 1)}
                        >
                          +
                        </button>
                      </div>
                    </td>
                    <td>{formatMXN(line.unitPriceCents * line.quantity)}</td>
                    <td>
                      <button
                        type="button"
                        className="link"
                        onClick={() => setItems((current) => removeItem(current, line.sku))}
                      >
                        Quitar
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
              <tfoot>
                <tr>
                  <td colSpan={4}>
                    {totals.units} pieza{totals.units === 1 ? '' : 's'}
                  </td>
                  <td colSpan={2}>
                    <strong>{formatMXN(totals.subtotalCents)}</strong>
                  </td>
                </tr>
              </tfoot>
            </table>
          </div>

          <aside className="card">
            <h2>Cotizar</h2>
            <div className="demo-profile">
              <p className="eyebrow">Cuenta de demostración</p>
              <p>
                <strong>{DEMO_PROFILE.name}</strong>
                <br />
                <span className="muted small">RFC {DEMO_PROFILE.rfc}</span>
              </p>
              <p className="muted small">
                Puntos disponibles: {DEMO_PROFILE.points.toLocaleString('es-MX')} · Línea de
                crédito: {formatMXN(DEMO_PROFILE.creditLimitCents)}
              </p>
            </div>

            <fieldset className="methods">
              <legend>Forma de pago</legend>
              {METHODS.map((option) => (
                <label key={option.value}>
                  <input
                    type="radio"
                    name="method"
                    value={option.value}
                    checked={method === option.value}
                    onChange={() => {
                      setMethod(option.value);
                      setQuote(null);
                    }}
                  />
                  {option.label}
                </label>
              ))}
            </fieldset>

            {method !== 'online' ? (
              <label className="points">
                <span>Puntos a canjear</span>
                <input
                  type="number"
                  min={0}
                  max={DEMO_PROFILE.points}
                  value={points}
                  onChange={(event) => {
                    setPoints(Number(event.target.value));
                    setQuote(null);
                  }}
                />
                <span className="muted small">Tope de canje: 30 % del subtotal.</span>
              </label>
            ) : null}

            <button
              type="button"
              className="cta full"
              onClick={requestQuote}
              disabled={loading}
            >
              {loading ? 'Cotizando…' : 'Cotizar en la API'}
            </button>

            {error ? <p className="error">{error}</p> : null}

            {quote ? (
              <dl className="quote">
                <dt>Subtotal</dt>
                <dd>{formatMXN(quote.subtotalCents)}</dd>
                <dt>Puntos aplicados</dt>
                <dd>
                  {quote.pointsUsed.toLocaleString('es-MX')} (−
                  {formatMXN(quote.pointsDiscountCents)})
                </dd>
                <dt>Crédito 30 días</dt>
                <dd>{formatMXN(quote.creditCents)}</dd>
                <dt>Pago en línea</dt>
                <dd>{formatMXN(quote.onlineCents)}</dd>
                <dt>Total a pagar</dt>
                <dd>
                  <strong>{formatMXN(quote.payableCents)}</strong>
                </dd>
              </dl>
            ) : (
              <p className="muted small">
                La cotización se calcula en la API con las reglas de puntos (2 % acumulado, tope
                de canje 30 %).
              </p>
            )}

            <button type="button" className="cta ghost full" disabled>
              Confirmar compra (F3, pendiente)
            </button>
          </aside>
        </section>
      )}
    </main>
  );
}
