# Instrucciones para desarrollar y compilar Ecommerce IAMET

Estas instrucciones aplican al repositorio completo. La especificación funcional y técnica está en [Arquitectura](docs/arquitectura-ecom-iamet.md). La operación del VPS se describe en [Despliegue](deploy/README.md).

## Arquitectura y raíz del código

Mantener el monolito modular. El proxy global enruta las solicitudes web al frontend y las de `/api` al backend. El frontend consume la API. El backend concentra las reglas de negocio y la persistencia en PostgreSQL. El worker procesa trabajos de Redis. Los archivos de imágenes y documentos se almacenan en R2.

| Ruta desde la raíz de Git | Responsabilidad |
|---|---|
| `apps/web/` | Tienda y administración en Next.js |
| `apps/api/` | API REST en NestJS |
| `apps/worker/` | Procesamiento en segundo plano |
| `packages/shared/`, `packages/ui/` | Código compartido y componentes de interfaz |
| `deploy/` | Compose, scripts, plantillas de entorno y configuración de Nginx |
| `docs/`, `.github/workflows/` | Arquitectura, modelo de datos y flujos de CI/CD |

La publicación v1.1 define las aplicaciones y paquetes como trabajo de F1. Al incorporarlos, situar el manifiesto del workspace pnpm, el package.json principal y el lockfile en la raíz de Git. Conservar la estructura al importar un ZIP: la raíz de Git debe contener directamente `deploy/` y `docs/`.

## Raíces previstas en IONOS

| Entorno | Raíz del checkout | Archivo privado esperado por deploy.sh |
|---|---|---|
| Staging | `/opt/apps/ecom-iamet/staging` | `.env.staging` en esa raíz |
| Producción | `/opt/apps/ecom-iamet/prod` | `.env.prod` en esa raíz |

Cada entorno tiene su propio checkout y sus propias credenciales. Versionar las plantillas en `deploy/` y mantener los valores reales fuera de Git y del contexto enviado a Docker. Confirmar en el VPS la red externa, el proxy y PostgreSQL antes del primer despliegue. Estas rutas expresan el diseño del repositorio y están pendientes de verificación en el servidor.

## Compatibilidad de compilación

El Compose de staging está versionado en `deploy/`. Su `build.context: ..` resuelve a la raíz del monorepo y desde allí busca `apps/web/Dockerfile` y `apps/api/Dockerfile`. Conservar esa relación. Copiar el YAML a la raíz del entorno haría que Docker usara como contexto el directorio padre, compartido por staging y producción.

**Pendiente del andamiaje v1.1.** El script `deploy/deploy.sh` cambia a la raíz del entorno y busca allí el YAML y `./migrate.sh`, aunque Git los conserva en `deploy/`. Antes del primer despliegue, alinear las rutas de despliegue, migración, rollback y Actions con el checkout real. Mantener Compose en `deploy/` y resolver el archivo privado desde la raíz del entorno. Verificar en producción la disponibilidad de cada imagen y etiqueta declarada.

Al revisar cambios de estructura, ejecutar desde la raíz del checkout de staging:

```bash
git rev-parse --show-toplevel
docker compose --env-file .env.staging -f deploy/docker-compose.staging.yml config --quiet
```

Una vez incorporada F1, comprobar con Node 22 y pnpm 9 los pasos de CI desde la raíz: instalación con `pnpm install --frozen-lockfile`, lint, tipos, pruebas y `pnpm build`. Validar además los Dockerfiles mediante `docker compose --env-file .env.staging -f deploy/docker-compose.staging.yml build`. La validación de configuración por sí sola no compila las imágenes. Si cambia una ruta, actualizar en la misma solicitud de cambios todos sus consumidores y esta guía.
