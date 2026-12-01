import { POINTS_RULES, formatMXN } from '@ecom/shared';
import { NeoButton } from '@ecom/ui';
import { parseProductQuery } from '../lib/query-hints';

const SAMPLE_PRODUCTS = [
  {
    sku: 'LAP-I9-126',
    name: 'Laptop profesional Core i9 128 GB RAM',
    priceCents: 6_032_000,
    stock: '4 en Demo Tijuana · 1 en Tecnología del Bajío',
  },
  {
    sku: 'LAP-I7-32',
    name: 'Laptop empresarial Core i7 32 GB RAM',
    priceCents: 3_450_000,
    stock: '7 en Demo CDMX Sur',
  },
  {
    sku: 'UPS-1500',
    name: 'UPS 1500 VA regulador',
    priceCents: 289_000,
    stock: '12 en Demo Tijuana',
  },
];

export default function HomePage() {
  const exampleQuery = 'computadora core i9 con 126 gb en ram';
  const hint = parseProductQuery(exampleQuery);

  return (
    <main>
      <section className="card">
        <p className="muted">ecom.iamet.mx · andamiaje F1</p>
        <h1>Tienda electrónica IAMET</h1>
        <p>
          Catálogo de nuestros distribuidores con existencias por almacén, entrega en varias
          direcciones, puntos por factura pagada y línea de crédito a 30 días.
        </p>
        <p className="muted">
          Puntos: {Math.round(POINTS_RULES.earnRate * 100)} % de cada factura pagada · canje máximo{' '}
          {Math.round(POINTS_RULES.redeemCapRatio * 100)} % del carrito · vigencia{' '}
          {POINTS_RULES.validityMonths} meses.
        </p>
        <NeoButton>Ver catálogo</NeoButton>
      </section>

      <section className="grid">
        {SAMPLE_PRODUCTS.map((product) => (
          <article key={product.sku} className="card">
            <h2>{product.name}</h2>
            <p className="muted">{product.stock}</p>
            <p>{formatMXN(product.priceCents)}</p>
          </article>
        ))}
      </section>

      <section className="card" style={{ marginTop: '2rem' }}>
        <h2>Asistente de IA (vista previa)</h2>
        <p className="muted">Consulta de ejemplo: “{exampleQuery}”</p>
        <p>
          Interpretación: procesador {hint.cpu ?? 'sin especificar'}, memoria{' '}
          {hint.ramGb ? `${hint.ramGb} GB` : 'sin especificar'}.
        </p>
      </section>
    </main>
  );
}
