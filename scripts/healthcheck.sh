#!/usr/bin/env bash
set -euo pipefail

PORT="${UPTIME_KUMA_PORT:-3001}"
case "${PORT}" in
  tcp://*) PORT="3001" ;;
esac
curl -fsSL --max-time 8 "http://127.0.0.1:${PORT}/" | grep -i "Uptime Kuma" >/dev/null
