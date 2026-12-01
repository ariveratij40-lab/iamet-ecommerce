# ecom.iamet.mx · Paquete de arquitectura

[![CI](https://github.com/ariveratij40-lab/iamet-ecommerce/actions/workflows/ci.yml/badge.svg)](https://github.com/ariveratij40-lab/iamet-ecommerce/actions/workflows/ci.yml)

Documento base para la construcción de la tienda electrónica en el VPS IONOS de IAMET: catálogo multi-distribuidor, inventario por almacén en toda la república, entregas en varias direcciones, puntos, crédito, cotizaciones en PDF, reportes y agente de IA.

## Contenido

| Archivo | Descripción |
|---|---|
| `ecom-iamet-arquitectura.pdf` | Documento completo (36 páginas, v1.1) listo para revisión |
| `docs/arquitectura-ecom-iamet.md` | Fuente editable del documento |
| `docs/modelo-datos.sql` | DDL base (58 tablas y 6 vistas) validado en PostgreSQL 16 + pgvector |
| `docs/pruebas-v1.1.sql` | Prueba funcional: reparto por almacén, 2 destinos, 3 envíos, cotización y reportes |
| `.github/workflows/ci.yml` | CI: compose, ShellCheck, lint, tipos, pruebas y build |
| `.github/workflows/deploy.yml` | CD por SSH a staging o producción con aprobación |
| `docs/diagramas/` | Fuentes Graphviz y D2 de las figuras |
| `deploy/docker-compose.staging.yml` | Compose de staging |
| `deploy/docker-compose.prod.yml` | Compose de producción |
| `deploy/.env.staging.example` | Variables de entorno de staging |
| `deploy/.env.prod.example` | Variables de entorno de producción |
| `deploy/deploy.sh` | Despliegue con verificación de salud y rollback automático |
| `deploy/migrate.sh` | Migraciones Prisma con espera de base |
| `deploy/rollback.sh` | Reversión a etiqueta anterior |
| `deploy/nginx/ecom.iamet.mx.conf` | Configuración de `global_nginx` (validada) |
| `deploy/README.md` | Guía de despliegue, respaldos y diagnóstico |
| `mockups/` | Mockups HTML/PNG de producto, checkout, asistente y admin de catálogo |

## Estado

- Diseño y andamiaje: completos.
- Despliegue en el VPS: pendiente de acceso SSH y de los secretos (pasarelas, PAC, IA, R2).

## Repositorio

Código y documentación en <https://github.com/ariveratij40-lab/iamet-ecommerce> (rama `main`). La estructura objetivo del monorepo es `apps/web`, `apps/api`, `apps/worker`, `packages/shared`, `packages/ui`, `deploy/`, `docs/` y `.github/workflows/`; en esta primera publicación van `deploy/`, `docs/`, los flujos y la documentación, y las carpetas de `apps/` y `packages/` se crean en la fase F1. Los cambios entran por *pull request* contra `main`, el CI valida Compose, ShellCheck, tipos, pruebas y build, y el despliegue se dispara con una etiqueta `v*` o manualmente desde Actions (staging o producción).
