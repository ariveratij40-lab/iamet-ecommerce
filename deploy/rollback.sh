#!/usr/bin/env bash
# =====================================================================
# rollback.sh · vuelve a una etiqueta de imagen anterior
# Uso: ./rollback.sh <staging|prod> [etiqueta]
# Sin etiqueta usa .previous_tag (la última versión buena registrada).
# =====================================================================
set -euo pipefail

ENVIRONMENT="${1:-}"
TAG="${2:-}"
if [[ "$ENVIRONMENT" != "staging" && "$ENVIRONMENT" != "prod" ]]; then
  echo "Uso: $0 <staging|prod> [etiqueta]" >&2
  exit 1
fi

APP_ROOT="/opt/apps/ecom-iamet/${ENVIRONMENT}"
cd "$APP_ROOT"

if [[ -z "$TAG" ]]; then
  TAG="$(cat .previous_tag 2>/dev/null || true)"
fi
if [[ -z "$TAG" ]]; then
  echo "ERROR: no hay etiqueta anterior registrada." >&2
  exit 1
fi
if ! docker image inspect "local/ecom-api:${TAG}" >/dev/null 2>&1; then
  echo "ERROR: la imagen local/ecom-api:${TAG} no existe en este host." >&2
  exit 1
fi

compose() { docker compose -f "docker-compose.${ENVIRONMENT}.yml" --env-file ".env.${ENVIRONMENT}" "$@"; }
export IMAGE_TAG="$TAG"

echo "Revirtiendo $ENVIRONMENT a la etiqueta $TAG"
compose up -d --remove-orphans

for _ in $(seq 1 36); do
  ok=1
  for name in "ecom_api_${ENVIRONMENT}" "ecom_web_${ENVIRONMENT}"; do
    status="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$name" 2>/dev/null || echo missing)"
    [[ "$status" == "healthy" ]] || ok=0
  done
  (( ok == 1 )) && break
  sleep 5
done

if (( ok == 1 )); then
  sed -i "s/^IMAGE_TAG=.*/IMAGE_TAG=${TAG}/" ".env.${ENVIRONMENT}"
  echo "Rollback correcto a $TAG"
else
  echo "ERROR: el rollback no quedó healthy; revisar logs con:" >&2
  echo "  docker compose -f docker-compose.${ENVIRONMENT}.yml logs --tail=100" >&2
  exit 1
fi
