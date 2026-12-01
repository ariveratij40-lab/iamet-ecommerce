#!/usr/bin/env bash
# =====================================================================
# rollback.sh · vuelve a una etiqueta de imagen anterior
# Uso: ./deploy/rollback.sh <staging|prod> [etiqueta]
# Sin etiqueta usa .previous_tag (la última versión buena registrada).
# =====================================================================
set -euo pipefail

ENVIRONMENT="${1:-}"
TAG="${2:-}"
if [[ "$ENVIRONMENT" != "staging" && "$ENVIRONMENT" != "prod" ]]; then
  echo "Uso: $0 <staging|prod> [etiqueta]" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_ROOT="${APP_ROOT:-$(dirname "$SCRIPT_DIR")}"
COMPOSE_FILE="$SCRIPT_DIR/docker-compose.${ENVIRONMENT}.yml"
ENV_FILE="$APP_ROOT/.env.${ENVIRONMENT}"

cd "$APP_ROOT"
[[ -f "$ENV_FILE" ]] || { echo "ERROR: falta $ENV_FILE" >&2; exit 1; }

if [[ -z "$TAG" ]]; then
  TAG="$(cat "$APP_ROOT/.previous_tag" 2>/dev/null || true)"
fi
if [[ -z "$TAG" ]]; then
  echo "ERROR: no hay etiqueta anterior registrada." >&2
  exit 1
fi
if ! docker image inspect "local/ecom-api:${TAG}" >/dev/null 2>&1; then
  echo "ERROR: la imagen local/ecom-api:${TAG} no existe en este host." >&2
  exit 1
fi

compose() { docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" "$@"; }
export IMAGE_TAG="$TAG"

echo "Revirtiendo $ENVIRONMENT a la etiqueta $TAG"
compose up -d --remove-orphans

ok=0
for _ in $(seq 1 36); do
  ok=1
  for name in "ecom_api_${ENVIRONMENT}" "ecom_web_${ENVIRONMENT}"; do
    status="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$name" 2>/dev/null || echo missing)"
    [[ "$status" == "healthy" ]] || ok=0
  done
  if (( ok == 1 )); then
    break
  fi
  sleep 5
done

if (( ok == 1 )); then
  sed -i "s/^IMAGE_TAG=.*/IMAGE_TAG=${TAG}/" "$ENV_FILE"
  echo "Rollback correcto a $TAG"
else
  echo "ERROR: el rollback no quedó healthy; revisar logs con:" >&2
  echo "  docker compose -f deploy/docker-compose.${ENVIRONMENT}.yml --env-file .env.${ENVIRONMENT} logs --tail=100" >&2
  exit 1
fi
