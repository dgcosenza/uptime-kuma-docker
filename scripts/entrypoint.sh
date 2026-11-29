#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -gt 0 ]; then
  case "$1" in
    node|/usr/local/bin/node)
      exec "$@"
      ;;
    --*)
      ;;
    *)
      exec "$@"
      ;;
  esac
fi

DATA_DIR="${DATA_DIR:-/app/data}"
if [ ! -w "${DATA_DIR}" ]; then
  if awk -v d="${DATA_DIR}" '$2 == d {f=1} END {exit !f}' /proc/mounts 2>/dev/null && [ "${ALLOW_EPHEMERAL_FALLBACK:-false}" != "true" ]; then
    echo "ERROR: Mounted volume ${DATA_DIR} is not writable by UID $(id -u):GID $(id -g)." >&2
    echo "Fix: run 'chown -R $(id -u):$(id -g) <host_data_dir>' or use a Docker named volume (or set ALLOW_EPHEMERAL_FALLBACK=true)." >&2
    exit 1
  fi
  echo "WARN: ${DATA_DIR} is not writable by uid $(id -u):$(id -g); using ephemeral /tmp/uptime-kuma-data." >&2
  DATA_DIR="/tmp/uptime-kuma-data"
  mkdir -p "${DATA_DIR}"
fi

export DATA_DIR="${DATA_DIR}/"
exec /usr/local/bin/node /app/server/server.js "--data-dir=${DATA_DIR}" "$@"
