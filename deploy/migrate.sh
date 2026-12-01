#!/usr/bin/env bash
# =====================================================================
# migrate.sh · aplica migraciones de Prisma dentro del contenedor API
# Uso: ./deploy/migrate.sh <staging|prod>
# Se ejecuta desde cualquier directorio: resuelve las rutas a partir
# de la ubicación del script dentro del checkout.
# =====================================================================
set -euo pipefail

ENVIRONMENT="${1:-}"
if [[ "$ENVIRONMENT" != "staging" && "$ENVIRONMENT" != "prod" ]]; then
  echo "Uso: $0 <staging|prod>" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_ROOT="${APP_ROOT:-$(dirname "$SCRIPT_DIR")}"
COMPOSE_FILE="$SCRIPT_DIR/docker-compose.${ENVIRONMENT}.yml"
ENV_FILE="$APP_ROOT/.env.${ENVIRONMENT}"

cd "$APP_ROOT"
[[ -f "$ENV_FILE" ]] || { echo "ERROR: falta $ENV_FILE" >&2; exit 1; }

compose() { docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" "$@"; }

# En F1 todavía no hay esquema Prisma; el despliegue no debe fallar por eso.
if [[ ! -f "$APP_ROOT/apps/api/prisma/schema.prisma" ]]; then
  echo "Sin apps/api/prisma/schema.prisma: no hay migraciones que aplicar en ${ENVIRONMENT}."
  exit 0
fi

# Espera a que la base global responda (hasta 60 s).
for attempt in $(seq 1 12); do
  if compose run --rm --no-deps -T api node -e "
    const { PrismaClient } = require('@prisma/client');
    const p = new PrismaClient();
    p.\$queryRaw\`SELECT 1\`.then(() => process.exit(0)).catch(() => process.exit(1));
  " >/dev/null 2>&1; then
    break
  fi
  echo "Esperando base de datos... intento ${attempt}/12"
  sleep 5
done

echo "Aplicando migraciones en ${ENVIRONMENT}"
compose run --rm --no-deps -T api npx prisma migrate deploy
