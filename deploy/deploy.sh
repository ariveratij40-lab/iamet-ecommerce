#!/usr/bin/env bash
# =====================================================================
# deploy.sh · despliegue de ecom.iamet.mx en el VPS IONOS
# Uso: ./deploy.sh <staging|prod>
# Requisitos: docker con compose v2, acceso al repositorio en
# /opt/apps/ecom-iamet/<entorno> y archivo .env.<entorno>.
# =====================================================================
set -euo pipefail

ENVIRONMENT="${1:-}"
if [[ "$ENVIRONMENT" != "staging" && "$ENVIRONMENT" != "prod" ]]; then
  echo "Uso: $0 <staging|prod>" >&2
  exit 1
fi

APP_ROOT="/opt/apps/ecom-iamet/${ENVIRONMENT}"
COMPOSE_FILE="docker-compose.${ENVIRONMENT}.yml"
ENV_FILE=".env.${ENVIRONMENT}"
HEALTH_TIMEOUT="${HEALTH_TIMEOUT:-240}"

cd "$APP_ROOT"
[[ -f "$ENV_FILE" ]] || { echo "ERROR: falta $APP_ROOT/$ENV_FILE" >&2; exit 1; }

TAG="${IMAGE_TAG:-$(git rev-parse --short=12 HEAD 2>/dev/null || date +%Y%m%d%H%M%S)}"
PREV_TAG="$(grep -E '^IMAGE_TAG=' "$ENV_FILE" | tail -1 | cut -d= -f2- || true)"
echo "$PREV_TAG" > .previous_tag
export IMAGE_TAG="$TAG"

compose() { docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" "$@"; }

log() { printf '\n[%s] %s\n' "$(date +%H:%M:%S)" "$*"; }

log "Desplegando $ENVIRONMENT con etiqueta $TAG (anterior: ${PREV_TAG:-ninguna})"

log "1/4 Construyendo imágenes"
compose build --pull

log "2/4 Aplicando migraciones"
./migrate.sh "$ENVIRONMENT"

log "3/4 Levantando contenedores"
compose up -d --remove-orphans

log "4/4 Verificando salud"
deadline=$((SECONDS + HEALTH_TIMEOUT))
while (( SECONDS < deadline )); do
  pending=0
  for name in "ecom_api_${ENVIRONMENT}" "ecom_web_${ENVIRONMENT}"; do
    status="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$name" 2>/dev/null || echo missing)"
    case "$status" in
      healthy) ;;
      *) pending=1 ;;
    esac
  done
  (( pending == 0 )) && break
  sleep 5
done

if (( pending == 0 )); then
  sed -i "s/^IMAGE_TAG=.*/IMAGE_TAG=${TAG}/" "$ENV_FILE"
  log "Despliegue correcto. Etiqueta activa: $TAG"
  docker image prune -f --filter "until=168h" >/dev/null || true
else
  log "ERROR: los contenedores no llegaron a 'healthy'. Revirtiendo a ${PREV_TAG:-ninguna}."
  compose logs --tail=80 api web || true
  if [[ -n "${PREV_TAG:-}" && "$PREV_TAG" != "$TAG" ]]; then
    IMAGE_TAG="$PREV_TAG" compose up -d --remove-orphans || true
  fi
  exit 1
fi
