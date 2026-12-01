# syntax=docker/dockerfile:1.7
# Imagen del backend: sirve la API (dist/main.js) y el worker (dist/worker.js).
# Compose construye con target "runner" y el contexto en la raíz del monorepo.

FROM node:22-alpine AS base
ENV PNPM_HOME=/pnpm
ENV PATH=$PNPM_HOME:$PATH
RUN npm install -g pnpm@11.25.0 && pnpm --version
WORKDIR /app

# --- Dependencias de desarrollo (incluye tipos y TypeScript) -----------------
FROM base AS deps
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml .npmrc ./
COPY packages/shared/package.json packages/shared/
COPY packages/ui/package.json packages/ui/
COPY apps/api/package.json apps/api/
COPY apps/worker/package.json apps/worker/
COPY apps/web/package.json apps/web/
RUN pnpm install --frozen-lockfile --filter @ecom/api... --filter @ecom/worker...

# --- Compilación --------------------------------------------------------------
FROM deps AS build
COPY tsconfig.base.json ./
COPY packages/shared packages/shared
COPY apps/api apps/api
COPY apps/worker apps/worker
# El servicio worker reutiliza esta imagen: su entrada se publica como dist/worker.js
RUN pnpm --filter @ecom/shared build \
 && pnpm --filter @ecom/worker build \
 && pnpm --filter @ecom/api build \
 && mkdir -p apps/api/dist/worker \
 && cp -a apps/worker/dist/. apps/api/dist/worker/ \
 && printf "require('./worker/main.js');\n" > apps/api/dist/worker.js \
 && test -f apps/api/dist/main.js \
 && test -f apps/api/dist/worker.js

# --- Dependencias de producción ----------------------------------------------
FROM base AS prod-deps
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml .npmrc ./
COPY packages/shared/package.json packages/shared/
COPY packages/ui/package.json packages/ui/
COPY apps/api/package.json apps/api/
COPY apps/worker/package.json apps/worker/
COPY apps/web/package.json apps/web/
# El worker se ejecuta dentro de la imagen de la API, así que sus dependencias
# de producción se fusionan en apps/api/node_modules (los enlaces relativos a
# node_modules/.pnpm conservan la misma profundidad).
RUN pnpm install --prod --frozen-lockfile --filter @ecom/api... --filter @ecom/worker... \
 && mkdir -p apps/api/node_modules \
 && cp -a apps/worker/node_modules/. apps/api/node_modules/

# --- Imagen final -------------------------------------------------------------
FROM node:22-alpine AS runner
ENV NODE_ENV=production
ENV PORT=4000
WORKDIR /app

COPY --from=prod-deps /app/node_modules ./node_modules
COPY --from=prod-deps /app/apps/api/node_modules ./apps/api/node_modules
COPY --from=prod-deps /app/packages/shared/node_modules ./packages/shared/node_modules
COPY --from=prod-deps /app/packages/shared/package.json ./packages/shared/package.json
COPY --from=build /app/packages/shared/dist ./packages/shared/dist
COPY --from=build /app/apps/api/dist ./apps/api/dist
COPY apps/api/package.json ./apps/api/package.json

# Salvaguarda en tiempo de construcción: ambos puntos de entrada deben existir.
RUN test -f apps/api/dist/main.js \
 && test -f apps/api/dist/worker.js \
 && node -e "require.resolve('bullmq', { paths: ['/app/apps/api/dist'] })"

WORKDIR /app/apps/api
EXPOSE 4000
USER node
CMD ["node", "dist/main.js"]
