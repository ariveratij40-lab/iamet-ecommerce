# Despliegue de ecom.iamet.mx en el VPS IONOS

Esta carpeta contiene Compose, scripts, plantillas de entorno y la configuración de `global_nginx`. **Aún no se ha ejecutado nada en el VPS**: requiere acceso SSH y los secretos de cada servicio.

## 1. Estructura

Cada entorno es un clon completo del repositorio. Los archivos Compose viven en `deploy/`, el `.env` privado en la raíz del clon y el contexto de build (`..` relativo a `deploy/`) es la raíz del monorepo:

```
/opt/apps/ecom-iamet/
├── staging/                        ← git clone del repositorio
│   ├── .env.staging                (copiado de deploy/.env.staging.example, chmod 600)
│   ├── .previous_tag
│   ├── deploy/
│   │   ├── docker-compose.staging.yml
│   │   ├── deploy.sh · migrate.sh · rollback.sh
│   │   └── nginx/ecom.iamet.mx.conf
│   ├── apps/web · apps/api · apps/worker
│   └── packages/shared · packages/ui
└── prod/                           ← otro clon, con .env.prod y deploy/docker-compose.prod.yml
```

Dentro de Compose, `env_file: ../.env.staging` se resuelve respecto de `deploy/`, es decir, la raíz del entorno. Los scripts calculan esa raíz a partir de su propia ubicación (`$(dirname "$0")/..`), así que funcionan igual si el clon se mueve.

## 2. Requisitos previos

### 2.1 Redes y proxy

```bash
docker network ls | grep infra_network
docker ps --format '{{.Names}}' | grep global_nginx
docker ps --format '{{.Names}}' | grep global_postgres_db
```

Los tres deben existir. El compose se conecta a `infra_network` como red externa y no crea Nginx ni PostgreSQL.

### 2.2 pgvector en el PostgreSQL global

```bash
docker exec global_postgres_db psql -U postgres -tAc \
  "SELECT name, default_version FROM pg_available_extensions WHERE name='vector';"
```

- **Si devuelve una fila**: todo listo.
- **Si no devuelve nada**: la imagen no trae pgvector. Dos opciones:
  1. Cambiar la imagen del contenedor global a `pgvector/pgvector:pg17` conservando el mismo volumen (coordinar ventana de mantenimiento, afecta a todos los proyectos).
  2. Plan B sin pgvector: guardar los embeddings como `float4[]` y calcular la similitud en la API. Más lento, pero suficiente hasta ~50 mil productos.

### 2.3 Bases y roles dedicados

```sql
-- como superusuario del contenedor global
CREATE ROLE ecom_iamet_staging LOGIN PASSWORD '...';
CREATE DATABASE ecom_iamet_staging OWNER ecom_iamet_staging;
CREATE ROLE ecom_iamet_prod LOGIN PASSWORD '...';
CREATE DATABASE ecom_iamet_prod OWNER ecom_iamet_prod;

\c ecom_iamet_staging
CREATE EXTENSION IF NOT EXISTS vector;
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE EXTENSION IF NOT EXISTS unaccent;
-- repetir en ecom_iamet_prod
```

### 2.4 DNS y TLS

- Registro `A` de `ecom.iamet.mx` apuntando a la IP del VPS.
- Certificado en `global_nginx` (mismo esquema que los demás dominios):

```bash
docker exec global_nginx certbot certonly --webroot -w /var/www/certbot \
  -d ecom.iamet.mx --email admin@iamet.mx --agree-tos --non-interactive
```

### 2.5 Cloudflare R2

- Bucket `iamet-assets`, prefijo `ecom/staging` y `ecom/prod`.
- CORS para `https://ecom.iamet.mx` (GET/HEAD) y para el dominio del admin.
- Dominio público `assets.iamet.mx` conectado al bucket.

## 3. Primer despliegue

```bash
# 1) Clonar el repositorio en la raíz del entorno
sudo mkdir -p /opt/apps/ecom-iamet
sudo chown -R "$USER":"$USER" /opt/apps/ecom-iamet
git clone https://github.com/ariveratij40-lab/iamet-ecommerce.git /opt/apps/ecom-iamet/staging
cd /opt/apps/ecom-iamet/staging

# 2) Variables de entorno en la raíz del clon (no dentro de deploy/)
cp deploy/.env.staging.example .env.staging
chmod 600 .env.staging
$EDITOR .env.staging       # completar secretos

# 3) Compilar y verificar las imágenes antes de levantar nada
docker compose --env-file .env.staging -f deploy/docker-compose.staging.yml build web api
docker run --rm --entrypoint sh local/ecom-api:staging -c 'ls dist/main.js dist/worker.js'

# 4) Desplegar
./deploy/deploy.sh staging
```

El script construye imágenes etiquetadas con el SHA de Git, aplica migraciones (en F1 aún no hay esquema Prisma y se omite), levanta los contenedores y espera a que `ecom_api_staging` y `ecom_web_staging` estén `healthy`. Si no lo logran, revierte a la etiqueta anterior.

El servicio `worker` no construye imagen propia: reutiliza `local/ecom-api:<tag>` y ejecuta `node dist/worker.js`, que el Dockerfile de la API genera a partir de `apps/worker`.

## 4. Publicar el dominio en global_nginx

```bash
docker cp /opt/apps/ecom-iamet/prod/deploy/nginx/ecom.iamet.mx.conf global_nginx:/etc/nginx/conf.d/ecom.iamet.mx.conf
docker exec global_nginx nginx -t
docker exec global_nginx nginx -s reload
```

Para staging, reemplazar `ecom_api_prod`/`ecom_web_prod` por `ecom_api_staging`/`ecom_web_staging` y usar un subdominio (`staging.ecom.iamet.mx`) o Basic Auth.

## 5. Operación

Ejecutar desde la raíz del entorno (`/opt/apps/ecom-iamet/prod` o `.../staging`):

| Tarea | Comando |
|---|---|
| Estado | `docker compose -f deploy/docker-compose.prod.yml --env-file .env.prod ps` |
| Logs | `docker compose -f deploy/docker-compose.prod.yml --env-file .env.prod logs -f api` |
| Reconstruir imágenes | `docker compose --env-file .env.prod -f deploy/docker-compose.prod.yml build web api` |
| Migrar | `./deploy/migrate.sh prod` |
| Revertir | `./deploy/rollback.sh prod <etiqueta>` |
| Reiniciar un servicio | `docker compose -f deploy/docker-compose.prod.yml --env-file .env.prod restart api` |
| Consola de base | `docker exec -it global_postgres_db psql -U ecom_iamet_prod -d ecom_iamet_prod` |

## 6. Respaldos

```bash
# /etc/cron.d/ecom-backup
0 2 * * * root docker exec global_postgres_db pg_dump -U ecom_iamet_prod -Fc ecom_iamet_prod \
  | gzip > /var/backups/ecom/ecom_$(date +\%F).dump.gz
```

Subir el archivo a R2 (`backups/ecom/`) con `rclone` o `aws s3 cp` y conservar 30 días. Probar la restauración una vez al mes en una base temporal:

```bash
gunzip -c ecom_2026-11-30.dump.gz | docker exec -i global_postgres_db pg_restore -U postgres -d ecom_restore_test
```

## 7. Diagnóstico rápido

| Síntoma | Revisar |
|---|---|
| 502 en el dominio | `docker ps` (¿contenedor caído?), `docker logs global_nginx` |
| 504 en el chat IA | `proxy_buffering off` y `proxy_read_timeout` en `/api/ai/` |
| Imágenes rotas | `R2_PUBLIC_URL`, CORS del bucket, prefijo correcto |
| Migración falla | `DATABASE_URL`, extensiones `vector`/`pg_trgm`, permisos del rol |
| Webhooks no procesan | firma del proveedor, `webhook_events` con error, reloj del VPS (`timedatectl`) |
| Búsqueda vacía | índice de Meilisearch no reconstruido: `docker compose -f deploy/docker-compose.prod.yml exec api node dist/jobs/reindex.js` |
| El worker no arranca | `docker logs ecom_worker_prod`; debe mostrar `[worker] escuchando ecom-invoices` y conectar a Redis |

## 8. Endurecimiento del host

```bash
sudo ufw allow OpenSSH
sudo ufw allow 80,443/tcp
sudo ufw enable
sudo apt install -y fail2ban unattended-upgrades
sudo timedatectl set-timezone America/Tijuana
```

No publicar los puertos 3000/4000/6379/7700: los contenedores solo se comunican por `infra_network` e `internal`.
