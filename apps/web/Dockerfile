# syntax=docker/dockerfile:1.7
# Imagen de la tienda (Next.js en modo standalone). Compose construye con
# target "runner" y el contexto en la raíz del monorepo.

FROM node:22-alpine AS base
ENV PNPM_HOME=/pnpm
ENV PATH=$PNPM_HOME:$PATH
ENV NEXT_TELEMETRY_DISABLED=1
RUN npm install -g pnpm@11.25.0 && pnpm --version
WORKDIR /app

# --- Dependencias -------------------------------------------------------------
FROM base AS deps
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml .npmrc ./
COPY packages/shared/package.json packages/shared/
COPY packages/ui/package.json packages/ui/
COPY apps/api/package.json apps/api/
COPY apps/worker/package.json apps/worker/
COPY apps/web/package.json apps/web/
RUN pnpm install --frozen-lockfile --filter @ecom/web...

# --- Compilación --------------------------------------------------------------
FROM deps AS build
ARG NEXT_PUBLIC_API_URL=https://ecom.iamet.mx/api
ENV NEXT_PUBLIC_API_URL=$NEXT_PUBLIC_API_URL
COPY tsconfig.base.json ./
COPY packages/shared packages/shared
COPY packages/ui packages/ui
COPY apps/web apps/web
RUN pnpm --filter @ecom/shared build \
 && pnpm --filter @ecom/web build \
 && test -f apps/web/.next/standalone/apps/web/server.js

# --- Imagen final -------------------------------------------------------------
FROM node:22-alpine AS runner
ENV NODE_ENV=production
ENV PORT=3000
ENV HOSTNAME=0.0.0.0
ENV NEXT_TELEMETRY_DISABLED=1
WORKDIR /app

COPY --from=build /app/apps/web/.next/standalone ./
COPY --from=build /app/apps/web/.next/static ./apps/web/.next/static
COPY --from=build /app/apps/web/public ./apps/web/public

RUN test -f apps/web/server.js \
 && mkdir -p apps/web/.next/cache \
 && chown -R node:node /app

USER node
EXPOSE 3000
CMD ["node", "apps/web/server.js"]
