#!/usr/bin/env bash
# Runs on the server from /opt/crmukupacha. Usage: deploy/deploy.sh <image reference>
set -euo pipefail

APP_IMAGE=$1

if grep -q '^APP_IMAGE=' .env; then
  sed -i "s|^APP_IMAGE=.*|APP_IMAGE=${APP_IMAGE}|" .env
else
  echo "APP_IMAGE=${APP_IMAGE}" >> .env
fi

docker compose pull
docker compose up -d --remove-orphans
deploy/wait_for_healthy.sh rails 300
docker image prune -f
