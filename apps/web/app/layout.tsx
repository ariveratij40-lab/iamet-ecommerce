import type { Metadata } from 'next';
import type { ReactNode } from 'react';
import './globals.css';

export const metadata: Metadata = {
  title: 'IAMET · Tienda electrónica',
  description:
    'Catálogo multi-distribuidor con inventario por almacén, puntos, línea de crédito y agente de IA.',
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="es-MX">
      <body>{children}</body>
    </html>
  );
}
