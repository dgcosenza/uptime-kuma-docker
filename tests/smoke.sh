#!/usr/bin/env bash
set -euo pipefail
IMAGE="${1:?Usage: $0 <image-ref>}"
CTR="uptime-kuma-smoke-$$"

cleanup() {
  docker rm -f "$CTR" >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker run -d --name "$CTR" \
  --cap-drop ALL --security-opt no-new-privileges:true \
  "$IMAGE" >/dev/null

for _ in $(seq 1 60); do
  st="$(docker inspect -f '{{.State.Health.Status}}' "$CTR")"
  [ "$st" = "healthy" ] && break
  sleep 2
done
if [ "$(docker inspect -f '{{.State.Health.Status}}' "$CTR")" != "healthy" ]; then
  docker logs "$CTR" || true
  exit 1
fi

[ "$(docker exec "$CTR" id -u)" = "1000" ]
docker exec "$CTR" curl -fsSL http://127.0.0.1:3001/ | grep -i "Uptime Kuma" >/dev/null

if docker exec -e UPTIME_KUMA_PORT=59999 "$CTR" /usr/local/bin/uptime-kuma-healthcheck; then
  echo "ERROR: healthcheck passed on closed port!" >&2
  exit 1
fi
echo "==> Uptime Kuma smoke test PASSED."
