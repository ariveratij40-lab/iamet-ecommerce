# Despliegue de ecom.iamet.mx en el VPS IONOS

Esta carpeta contiene el andamiaje de despliegue. **Aún no se ha ejecutado nada en el VPS**: requiere acceso SSH y los secretos de cada servicio.

## 1. Estructura

```
/opt/apps/ecom-iamet/
├── staging/
│   ├── docker-compose.staging.yml
│   ├── .env.staging          (creado desde .env.staging.example, chmod 600)
│   ├── .previous_tag
│   └── releases/
└── prod/
    ├── docker-compose.prod.yml
    ├── .env.prod
    ├── .previous_tag
    └── releases/
```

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
# 1) Copiar el proyecto
sudo mkdir -p /opt/apps/ecom-iamet/{staging,prod}
sudo chown -R "$USER":"$USER" /opt/apps/ecom-iamet
git clone <repositorio> /opt/apps/ecom-iamet/staging

# 2) Variables de entorno
cd /opt/apps/ecom-iamet/staging
cp /ruta/deploy/.env.staging.example .env.staging
chmod 600 .env.staging
$EDITOR .env.staging       # completar secretos

# 3) Permisos de scripts
chmod +x deploy.sh migrate.sh rollback.sh

# 4) Desplegar
./deploy.sh staging
```

El script construye imágenes etiquetadas con el SHA de Git, aplica migraciones, levanta los contenedores y espera a que `ecom_api_staging` y `ecom_web_staging` estén `healthy`. Si no lo logran, revierte a la etiqueta anterior.

## 4. Publicar el dominio en global_nginx

```bash
docker cp /ruta/deploy/nginx/ecom.iamet.mx.conf global_nginx:/etc/nginx/conf.d/ecom.iamet.mx.conf
docker exec global_nginx nginx -t
docker exec global_nginx nginx -s reload
```

Para staging, reemplazar `ecom_api_prod`/`ecom_web_prod` por `ecom_api_staging`/`ecom_web_staging` y usar un subdominio (`staging.ecom.iamet.mx`) o Basic Auth.

## 5. Operación

| Tarea | Comando |
|---|---|
| Estado | `docker compose -f docker-compose.prod.yml ps` |
| Logs | `docker compose -f docker-compose.prod.yml logs -f api` |
| Migrar | `./migrate.sh prod` |
| Revertir | `./rollback.sh prod <etiqueta>` |
| Reiniciar un servicio | `docker compose -f docker-compose.prod.yml restart api` |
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
| Búsqueda vacía | índice de Meilisearch no reconstruido: `docker compose exec api node dist/jobs/reindex.js` |

## 8. Endurecimiento del host

```bash
sudo ufw allow OpenSSH
sudo ufw allow 80,443/tcp
sudo ufw enable
sudo apt install -y fail2ban unattended-upgrades
sudo timedatectl set-timezone America/Tijuana
```

No publicar los puertos 3000/4000/6379/7700: los contenedores solo se comunican por `infra_network` e `internal`.
