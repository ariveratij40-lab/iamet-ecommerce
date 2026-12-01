# Instrucciones para desarrollar y compilar Ecommerce IAMET

Estas instrucciones aplican al repositorio completo. La especificación funcional y técnica está en [Arquitectura](docs/arquitectura-ecom-iamet.md). La operación del VPS se describe en [Despliegue](deploy/README.md).

## Arquitectura y raíz del código

Mantener el monolito modular. El proxy global enruta las solicitudes web al frontend y las de `/api` al backend. El frontend consume la API. El backend concentra las reglas de negocio y la persistencia en PostgreSQL. El worker procesa trabajos de Redis. Los archivos de imágenes y documentos se almacenan en R2.

| Ruta desde la raíz de Git | Responsabilidad |
|---|---|
| `apps/web/` | Tienda y administración en Next.js |
| `apps/api/` | API REST en NestJS sobre Fastify; su imagen también contiene `dist/worker.js` |
| `apps/worker/` | Colas y procesadores BullMQ que ejecuta la imagen de la API |
| `packages/shared/`, `packages/ui/` | Reglas y esquemas Zod, y componentes de interfaz |
| `deploy/` | Compose, scripts, plantillas de entorno y configuración de Nginx |
| `docs/`, `.github/workflows/` | Arquitectura, modelo de datos y flujos de CI/CD |

El workspace pnpm (`package.json`, `pnpm-workspace.yaml`, `pnpm-lock.yaml`, `.npmrc`) vive en la raíz de Git. Conservar la estructura al importar un ZIP: la raíz de Git debe contener directamente `deploy/`, `apps/`, `packages/` y `docs/`.

El backend se compila con `tsc` a `apps/api/dist/` (entrada `main.js`) y el worker a `apps/worker/dist/` (entrada `main.js`). El Dockerfile de la API publica el worker como `apps/api/dist/worker.js` más la carpeta `dist/worker/`; el servicio `worker` de Compose reutiliza esa misma imagen y ejecuta `node dist/worker.js`.

## Raíces previstas en IONOS

| Entorno | Raíz del checkout | Archivo privado esperado por deploy.sh |
|---|---|---|
| Staging | `/opt/apps/ecom-iamet/staging` | `.env.staging` en esa raíz |
| Producción | `/opt/apps/ecom-iamet/prod` | `.env.prod` en esa raíz |

Cada entorno tiene su propio checkout y sus propias credenciales. Versionar las plantillas en `deploy/` y mantener los valores reales fuera de Git y del contexto enviado a Docker. Confirmar en el VPS la red externa, el proxy y PostgreSQL antes del primer despliegue. Estas rutas expresan el diseño del repositorio y están pendientes de verificación en el servidor.

## Compatibilidad de compilación

El Compose de staging está versionado en `deploy/`. Su `build.context: ..` resuelve a la raíz del monorepo y desde allí busca `apps/web/Dockerfile` y `apps/api/Dockerfile`; ambos usan el target `runner`. Conservar esa relación. Copiar el YAML a la raíz del entorno haría que Docker usara como contexto el directorio padre, compartido por staging y producción.

**Resuelto en F1.** Los scripts `deploy.sh`, `migrate.sh` y `rollback.sh` ya no asumen que el YAML y los scripts están en la raíz del entorno: calculan su ubicación con `$(dirname "$0")`, usan `deploy/docker-compose.<entorno>.yml` y leen `.env.<entorno>` desde la raíz del checkout. Compose lee ese archivo con `env_file: ../.env.<entorno>`. El flujo `deploy.yml` invoca `./deploy/deploy.sh <entorno>` desde la raíz del clon.

Al revisar cambios de estructura, ejecutar desde la raíz del checkout de staging:

```bash
git rev-parse --show-toplevel
docker compose --env-file .env.staging -f deploy/docker-compose.staging.yml config --quiet
docker compose --env-file .env.staging -f deploy/docker-compose.staging.yml build web api
docker run --rm --entrypoint sh local/ecom-api:staging -c 'ls dist/main.js dist/worker.js'
```

Con Node 22 y pnpm 11, los pasos de CI desde la raíz son `pnpm install --frozen-lockfile`, `pnpm lint`, `pnpm typecheck`, `pnpm test` y `pnpm build`. El CI repite la construcción de imágenes con el Compose de staging y verifica dentro de la imagen de la API que existan `dist/main.js` y `dist/worker.js`. Si cambia una ruta, actualizar en la misma solicitud de cambios todos sus consumidores y esta guía.
