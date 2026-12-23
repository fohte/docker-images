# syntax=docker/dockerfile:1

# renovate:git-digest datasource=git-refs depName=mf-dashboard packageName=https://github.com/fohte/mf-dashboard
ARG IMAGE_VERSION=8efe35c3f5a2ce67f2f719524ab0865081711d0f

FROM scratch AS source
ARG IMAGE_VERSION
ADD https://github.com/fohte/mf-dashboard.git#${IMAGE_VERSION} /source

FROM node:26.13.0-bookworm-slim AS builder
WORKDIR /app
ENV PNPM_HOME=/pnpm \
    COREPACK_HOME=/pnpm/corepack \
    COREPACK_ENABLE_DOWNLOAD_PROMPT=0 \
    PNPM_CONFIG_VERIFY_DEPS_BEFORE_RUN=false \
    PATH=/pnpm:$PATH

RUN mkdir -p /pnpm \
    && npm install --global corepack@0.36.0 \
    && corepack enable

COPY --from=source /source/pnpm-workspace.yaml /source/pnpm-lock.yaml /source/package.json ./
COPY --from=source /source/apps/mcp/package.json ./apps/mcp/
COPY --from=source /source/apps/mcp/tsdown.config.ts ./apps/mcp/
COPY --from=source /source/packages/db/package.json ./packages/db/
COPY --from=source /source/packages/date-utils/package.json ./packages/date-utils/
COPY --from=source /source/packages/analytics/package.json ./packages/analytics/

RUN package_manager=$(node -p "require('./package.json').packageManager") \
    && corepack prepare "$package_manager" --activate \
    && pnpm install --frozen-lockfile --filter "@mf-dashboard/mcp..." --ignore-scripts

COPY --from=source /source/ .
RUN pnpm --filter "@mf-dashboard/mcp" build \
    && pnpm --filter "@mf-dashboard/mcp" --prod deploy --ignore-scripts /out \
    && cp apps/mcp/dist/index.cjs /out/dist/index.cjs

FROM node:26.13.0-bookworm-slim AS runner
WORKDIR /app
ENV NODE_ENV=production
COPY --from=builder --chown=node:node /out/ ./
LABEL org.opencontainers.image.source="https://github.com/fohte/docker-images"
USER node
CMD ["node", "dist/index.cjs"]
