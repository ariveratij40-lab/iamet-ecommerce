import Link from 'next/link';
import { formatMXN, totalStock } from '@ecom/shared';
import { fetchProducts } from '../lib/api';

export const dynamic = 'force-dynamic';

export default async function HomePage({
  searchParams,
}: {
  searchParams: Promise<{ q?: string }>;
}) {
  const { q } = await searchParams;
  const { items, source } = await fetchProducts(q);

  return (
    <main>
      <section className="hero">
        <p className="eyebrow">Catálogo de distribuidores · existencias por almacén</p>
        <h1>Equipa a tu empresa con entrega en toda la república</h1>
        <p className="muted">
          Consulta en qué almacén está cada pieza, arma tu carrito y cotiza con puntos, línea de
          crédito o pago en línea.
        </p>
        <form className="search" action="/">
          <input
            type="search"
            name="q"
            defaultValue={q ?? ''}
            placeholder="Busca: laptop i9, antivirus, mochila, UPS…"
            aria-label="Buscar productos"
          />
          <button type="submit">Buscar</button>
        </form>
        <p className="source">
          {source === 'api' ? (
            <span className="badge ok">Conectado a la API</span>
          ) : (
            <span className="badge warn">Datos de muestra (la API no respondió)</span>
          )}
          {q ? <span className="muted"> · resultados para “{q}”</span> : null}
        </p>
      </section>

      <section className="grid">
        {items.length === 0 ? (
          <article className="card">
            <h2>Sin resultados</h2>
            <p className="muted">Prueba con “i9”, “UPS”, “Office” o limpia la búsqueda.</p>
          </article>
        ) : (
          items.map((product) => {
            const stock = totalStock(product);
            return (
              <article key={product.sku} className="card product">
                <p className="eyebrow">
                  {product.brand} · {product.category}
                </p>
                <h2>
                  <Link href={`/productos/${product.sku}`}>{product.name}</Link>
                </h2>
                <p className="price">{formatMXN(product.priceCents)}</p>
                <p className={stock > 0 ? 'stock' : 'stock out'}>
                  {stock > 0 ? `${stock} piezas disponibles` : 'Sin existencias'}
                </p>
                <ul className="warehouses">
                  {product.warehouses.map((warehouse) => (
                    <li key={warehouse.warehouseCode}>
                      <span>{warehouse.warehouseName}</span>
                      <span className="muted">
                        {warehouse.city}, {warehouse.state} · {warehouse.available}
                      </span>
                    </li>
                  ))}
                </ul>
                <Link className="cta" href={`/productos/${product.sku}`}>
                  Ver ficha y agregar
                </Link>
              </article>
            );
          })
        )}
      </section>
    </main>
  );
}
