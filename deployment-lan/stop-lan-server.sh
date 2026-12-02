#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
docker compose --env-file .env.lan -f docker-compose.lan.yml down
echo 'DII services stopped. PostgreSQL data volume is preserved.'
