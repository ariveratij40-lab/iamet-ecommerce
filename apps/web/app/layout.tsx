import type { Metadata, Viewport } from 'next';
import Link from 'next/link';
import type { ReactNode } from 'react';
import { CartLink } from '../components/cart-link';
import './globals.css';

export const metadata: Metadata = {
  title: 'IAMET · Tienda electrónica',
  description:
    'Catálogo multi-distribuidor con inventario por almacén, puntos, línea de crédito y agente de IA.',
};

export const viewport: Viewport = {
  width: 'device-width',
  initialScale: 1,
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="es-MX">
      <body>
        <header className="topbar">
          <Link className="brand" href="/">
            <span className="brand-mark">IAMET</span>
            <span className="brand-sub">Tienda electrónica</span>
          </Link>
          <nav className="nav">
            <Link className="nav-link" href="/">
              Catálogo
            </Link>
            <CartLink />
          </nav>
        </header>
        {children}
        <footer className="footer">
          <p>Vista previa F1 · datos de prueba · cliente demo sin contraseña</p>
        </footer>
      </body>
    </html>
  );
}
