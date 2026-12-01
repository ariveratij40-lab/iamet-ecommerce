# ecom.iamet.mx · Tienda electrónica B2B

[![CI](https://github.com/ariveratij40-lab/iamet-ecommerce/actions/workflows/ci.yml/badge.svg)](https://github.com/ariveratij40-lab/iamet-ecommerce/actions/workflows/ci.yml)

Monorepo de la tienda electrónica de IAMET en el VPS IONOS: catálogo multi-distribuidor, inventario por almacén en toda la república, entregas en varias direcciones, puntos, crédito, cotizaciones en PDF, reportes y agente de IA. La especificación completa está en el [documento de arquitectura](ecom-iamet-arquitectura.pdf) y las reglas de trabajo del repositorio en [AGENTS.md](AGENTS.md).

## Estructura

| Ruta | Descripción |
|---|---|
| `apps/web/` | Tienda y administración (Next.js 16, React 19, salida *standalone*) |
| `apps/api/` | API REST (NestJS 12 sobre Fastify); su imagen incluye `dist/worker.js` |
| `apps/worker/` | Colas y procesadores BullMQ que ejecuta la imagen de la API |
| `packages/shared/` | Reglas de puntos, dinero, checkout y entrega con esquemas Zod |
| `packages/ui/` | Componentes de interfaz con diseño neumórfico |
| `deploy/` | Compose de staging y producción, scripts, Nginx y guía de despliegue |
| `docs/` | Arquitectura, modelo de datos (58 tablas, 6 vistas) y pruebas |
| `.github/workflows/` | `ci.yml` (calidad e imágenes) y `deploy.yml` (CD por SSH) |

El workspace pnpm vive en la raíz: `package.json`, `pnpm-workspace.yaml`, `pnpm-lock.yaml` y `.npmrc` (enlaces planos para simplificar las imágenes Docker).

## Desarrollo local

Requiere Node 22 y pnpm 11.

```bash
pnpm install
pnpm lint          # ESLint
pnpm typecheck     # tsc --noEmit en cada paquete
pnpm test          # Vitest (shared, api, worker y web)
pnpm build         # shared, worker, api y web
pnpm dev:api       # API en http://localhost:4000
pnpm dev:web       # tienda en http://localhost:3000
```

La API expone `GET /health`, `GET /api/catalog/products?q=` y `POST /api/checkout/quote`.

## Imágenes y despliegue

Las imágenes se construyen con el Compose de staging, que vive en `deploy/` y usa la raíz del monorepo como contexto:

```bash
cp deploy/.env.staging.example .env.staging   # completar secretos
docker compose --env-file .env.staging -f deploy/docker-compose.staging.yml build web api
docker run --rm --entrypoint sh local/ecom-api:staging -c 'ls dist/main.js dist/worker.js'
```

El servicio `worker` no tiene imagen propia: reutiliza `local/ecom-api:<etiqueta>` y ejecuta `node dist/worker.js`. En el VPS, cada entorno es un clon en `/opt/apps/ecom-iamet/{staging,prod}` con su `.env` en la raíz y el despliegue se hace con `./deploy/deploy.sh <entorno>`; los detalles están en la [guía de despliegue](deploy/README.md).

## Estado

- Diseño, modelo de datos y despliegue documentados (v1.1).
- F1: workspace pnpm, apps web/api/worker, Dockerfiles con target `runner` y rutas de despliegue alineadas al clon limpio.
- Pendiente: despliegue real en el VPS (requiere SSH y secretos), Prisma/PostgreSQL conectado, autenticación, pagos y agente de IA.
