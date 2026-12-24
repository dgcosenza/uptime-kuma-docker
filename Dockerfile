# syntax=docker/dockerfile:1.7

ARG NODE_BASE=node:24-trixie-slim@sha256:83079001d4ca6bf276035aa1c7b819b9542fc87a858a4fdc52ccc014bbf92143
ARG DEBIAN_BASE=debian:13.8-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
ARG UPTIME_KUMA_VERSION=2.5.13

FROM ${NODE_BASE} AS builder

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

ARG UPTIME_KUMA_VERSION
ARG DEBIAN_FRONTEND=noninteractive
WORKDIR /app

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        g++ \
        git \
        jq \
        make \
        python3 \
    && rm -rf /var/lib/apt/lists/* \
    && curl -fsSL "https://github.com/louislam/uptime-kuma/archive/refs/tags/${UPTIME_KUMA_VERSION}.tar.gz" \
        | tar -xz -C /app --strip-components=1 \
    && curl -fsSL "https://github.com/louislam/uptime-kuma/releases/download/${UPTIME_KUMA_VERSION}/dist.tar.gz" \
        | tar -xz -C /app \
    && rm -f /app/package-lock.json \
    && if [ -f /app/.npmrc ]; then sed -i '/^min-release-age=/d' /app/.npmrc; fi \
    && jq ' \
      .dependencies["@grpc/grpc-js"] = "^1.14.5" | \
      .dependencies["axios"] = "^0.36.0" | \
      .dependencies["jsonata"] = "^2.2.1" | \
      .dependencies["mongodb"] = "^7.8.0" | \
      .dependencies["mssql"] = "^12.8.9" | \
      .dependencies["mysql2"] = "^3.23.1" | \
      .dependencies["nodemailer"] = "^10.1.4" | \
      .dependencies["protobufjs"] = "^7.6.3" | \
      .dependencies["qs"] = "^6.16.1" | \
      .dependencies["semver"] = "^7.8.6" | \
      .dependencies["tar"] = "^7.5.21" | \
      .dependencies["ws"] = "^8.23.1" | \
      .overrides = { \
        "@azure/msal-node": "^7.1.0", \
        "@grpc/grpc-js": "^1.14.5", \
        "@tootallnate/once": "^3.0.1", \
        "axios": "^0.36.0", \
        "css-what": "^8.1.0", \
        "domutils": "^4.1.0", \
        "engine.io": "^6.6.12", \
        "fast-xml-parser": "^5.12.0", \
        "glob": "^14.0.2", \
        "jsonata": "^2.2.1", \
        "lodash": "^4.18.1", \
        "minimatch": "^11.0.1", \
        "mongodb": "^7.8.0", \
        "mssql": "^12.8.9", \
        "mysql2": "^3.23.1", \
        "nodemailer": "^10.1.4", \
        "parse5": "^8.1.1", \
        "protobufjs": "^7.6.3", \
        "qs": "^6.16.1", \
        "semver": "^7.8.6", \
        "tar": "^7.5.21", \
        "tedious": "^20.4.1", \
        "ws": "^8.23.1" \
      }' /app/package.json > /app/package.json.tmp \
    && mv /app/package.json.tmp /app/package.json \
    && PUPPETEER_SKIP_CHROMIUM_DOWNLOAD=1 npm install --omit=dev --no-audit --no-fund \
    && jq '.dependencies["tar"] = "^8.1.0" | .overrides["tar"] = "^8.1.0"' /app/package.json > /app/package.json.tmp \
    && mv /app/package.json.tmp /app/package.json \
    && PUPPETEER_SKIP_CHROMIUM_DOWNLOAD=1 npm install --omit=dev --no-audit --no-fund --ignore-scripts \
    && rm -rf /app/.git /app/.github /app/docker /app/test /root/.npm

FROM ${DEBIAN_BASE} AS runtime-root

ARG DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
    && apt-get -y upgrade \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        iputils-ping \
        libatomic1 \
        libsqlite3-0 \
        libstdc++6 \
        sqlite3 \
        tini \
        tzdata \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --gid 1000 kuma \
    && useradd --uid 1000 --gid 1000 --home-dir /app --shell /usr/sbin/nologin kuma \
    && mkdir -p /app/data \
    && chown -R 1000:1000 /app

COPY --from=builder /usr/local/bin/node /usr/local/bin/node
COPY --from=builder --chown=1000:1000 /app /app
COPY --chmod=0755 scripts/entrypoint.sh /usr/local/bin/uptime-kuma-entrypoint
COPY --chmod=0755 scripts/healthcheck.sh /usr/local/bin/uptime-kuma-healthcheck

# ---- Final stage: flattened rootfs (zero base-upgrade waste in Dive) ----
FROM scratch AS runtime

ARG UPTIME_KUMA_VERSION
ARG BUILD_DATE=unknown
ARG IMAGE_REVISION=""
ARG IMAGE_SOURCE="https://github.com/dgcosenza/uptime-kuma-docker"

# hadolint ignore=DL3067
COPY --from=runtime-root / /

ENV PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

ENV TZ=Etc/UTC \
    NODE_ENV=production \
    UPTIME_KUMA_IS_CONTAINER=1 \
    UPTIME_KUMA_HOST=0.0.0.0 \
    UPTIME_KUMA_PORT=3001 \
    DATA_DIR=/app/data

WORKDIR /app
VOLUME ["/app/data"]
EXPOSE 3001/tcp

USER 1000:1000

HEALTHCHECK --interval=30s --timeout=10s --start-period=45s --retries=3 \
    CMD ["/usr/local/bin/uptime-kuma-healthcheck"]

ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/uptime-kuma-entrypoint"]

LABEL org.opencontainers.image.title="Uptime Kuma Self-Hosted Monitoring (Debian 13)" \
      org.opencontainers.image.description="Hardened, rootless multi-arch Uptime Kuma monitoring server on Debian 13 (trixie-slim) + Node 24 LTS with 0 fixable CVEs, maintained by Daniel G. Cosenza from FNX Labs." \
      org.opencontainers.image.url="https://hub.docker.com/r/dgcosenza/uptime-kuma" \
      org.opencontainers.image.source="${IMAGE_SOURCE}" \
      org.opencontainers.image.documentation="${IMAGE_SOURCE}#readme" \
      org.opencontainers.image.version="${UPTIME_KUMA_VERSION}" \
      org.opencontainers.image.revision="${IMAGE_REVISION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.vendor="Daniel G. Cosenza from FNX Labs" \
      org.opencontainers.image.authors="Daniel G. Cosenza from FNX Labs" \
      io.github.dgcosenza.uptime-kuma.upstream_version="${UPTIME_KUMA_VERSION}"
