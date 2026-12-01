import path from 'node:path';
import type { NextConfig } from 'next';

const nextConfig: NextConfig = {
  // La imagen runner copia .next/standalone y ejecuta apps/web/server.js.
  output: 'standalone',
  // El trazado de archivos debe partir de la raíz del monorepo.
  outputFileTracingRoot: path.join(process.cwd(), '../..'),
  transpilePackages: ['@ecom/ui', '@ecom/shared'],
  reactStrictMode: true,
  poweredByHeader: false,
};

export default nextConfig;
