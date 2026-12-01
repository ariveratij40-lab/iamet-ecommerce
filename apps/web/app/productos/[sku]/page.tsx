import Link from 'next/link';
import { notFound } from 'next/navigation';
import { formatMXN, totalStock } from '@ecom/shared';
import { AddToCart } from '../../../components/add-to-cart';
import { fetchProduct } from '../../../lib/api';

export const dynamic = 'force-dynamic';

export default async function ProductPage({ params }: { params: Promise<{ sku: string }> }) {
  const { sku } = await params;
  const product = await fetchProduct(sku);
  if (!product) notFound();

  const stock = totalStock(product);
  const warehouse =
    product.warehouses.find((entry) => entry.available > 0) ?? product.warehouses[0];

  return (
    <main>
      <p className="crumbs">
        <Link href="/">Catálogo</Link> / {product.sku}
      </p>
      <section className="detail">
        <div className="card">
          <p className="eyebrow">
            {product.brand} · {product.category}
          </p>
          <h1>{product.name}</h1>
          <p className="muted">{product.description}</p>
          <p className="price big">{formatMXN(product.priceCents)}</p>
          <dl className="specs">
            {product.cpu ? (
              <>
                <dt>Procesador</dt>
                <dd>Core {product.cpu.toUpperCase()}</dd>
              </>
            ) : null}
            {product.ramGb ? (
              <>
                <dt>Memoria</dt>
                <dd>{product.ramGb} GB RAM</dd>
              </>
            ) : null}
            <dt>SKU</dt>
            <dd>{product.sku}</dd>
            <dt>Existencias</dt>
            <dd>{stock} piezas</dd>
          </dl>
          {warehouse ? (
            <AddToCart
              item={{
                sku: product.sku,
                name: product.name,
                unitPriceCents: product.priceCents,
                warehouseCode: warehouse.warehouseCode,
                warehouseName: warehouse.warehouseName,
              }}
            />
          ) : (
            <p className="stock out">Producto sin existencias; no se puede agregar.</p>
          )}
        </div>

        <aside className="card">
          <h2>Disponibilidad por almacén</h2>
          <table className="table">
            <thead>
              <tr>
                <th>Almacén</th>
                <th>Ubicación</th>
                <th>Piezas</th>
              </tr>
            </thead>
            <tbody>
              {product.warehouses.map((entry) => (
                <tr key={entry.warehouseCode}>
                  <td>{entry.warehouseName}</td>
                  <td className="muted">
                    {entry.city}, {entry.state}
                  </td>
                  <td>{entry.available}</td>
                </tr>
              ))}
            </tbody>
          </table>
          <p className="muted small">
            Los almacenes pertenecen a los distribuidores. La entrega se reparte entre destinos
            según existencias.
          </p>
        </aside>
      </section>
    </main>
  );
}
