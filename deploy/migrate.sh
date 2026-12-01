#!/usr/bin/env bash
# =====================================================================
# migrate.sh · aplica migraciones de Prisma dentro del contenedor API
# Uso: ./migrate.sh <staging|prod>
# =====================================================================
set -euo pipefail

ENVIRONMENT="${1:-}"
if [[ "$ENVIRONMENT" != "staging" && "$ENVIRONMENT" != "prod" ]]; then
  echo "Uso: $0 <staging|prod>" >&2
  exit 1
fi

APP_ROOT="/opt/apps/ecom-iamet/${ENVIRONMENT}"
cd "$APP_ROOT"

compose() { docker compose -f "docker-compose.${ENVIRONMENT}.yml" --env-file ".env.${ENVIRONMENT}" "$@"; }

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
