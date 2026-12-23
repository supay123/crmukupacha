#!/usr/bin/env bash
# Waits until a compose service reports healthy. Usage: wait_for_healthy.sh <service> [timeout_seconds]
set -euo pipefail

SERVICE=$1
TIMEOUT=${2:-300}
INTERVAL=5
waited=0

while [ "$waited" -lt "$TIMEOUT" ]; do
  container_id=$(docker compose ps -q "$SERVICE")
  if [ -n "$container_id" ]; then
    status=$(docker inspect -f '{{.State.Health.Status}}' "$container_id")
    if [ "$status" = "healthy" ]; then
      echo "$SERVICE is healthy"
      exit 0
    fi
  fi
  sleep "$INTERVAL"
  waited=$((waited + INTERVAL))
done

echo "$SERVICE did not become healthy within ${TIMEOUT}s" >&2
docker compose logs --tail=100 "$SERVICE" >&2
exit 1
