#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
command -v docker >/dev/null || { echo 'Docker is required. Install Docker Engine/Desktop first.'; exit 1; }
docker compose version >/dev/null || { echo 'Docker Compose v2 is required.'; exit 1; }
[ -f backend/.env ] || { cp backend/.env.example backend/.env; echo 'Created backend/.env. Edit it and set a strong JWT_SECRET before continuing.'; exit 1; }
if [ ! -f .env.lan ]; then
  DB_PASS="$(python3 -c 'import secrets; print(secrets.token_urlsafe(32))')"
  LAN_IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
  [ -n "$LAN_IP" ] || LAN_IP="127.0.0.1"
  cat > .env.lan <<EOF
DII_DB_PASSWORD=$DB_PASS
DII_CORS_ORIGINS=http://localhost:5050,http://127.0.0.1:5050,http://$LAN_IP:5050
EOF
  chmod 600 .env.lan
  echo "Created .env.lan with a generated database password. Keep it private."
fi
LAN_IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
[ -n "$LAN_IP" ] || LAN_IP="127.0.0.1"
if ! grep -q "http://$LAN_IP:5050" .env.lan; then
  echo "LAN IP changed to $LAN_IP. Add http://$LAN_IP:5050 to DII_CORS_ORIGINS in .env.lan, then rerun."
  exit 1
fi
cd frontend
flutter build web --release --no-wasm-dry-run --dart-define="API_BASE=http://$LAN_IP:8004"
cd "$ROOT"
docker compose --env-file .env.lan -f docker-compose.lan.yml up -d --build
printf '\nDII Digital Library is running.\nWebsite: http://%s:5050\nAPI health: http://%s:8004/health\nAPI docs: http://%s:8004/docs\n' "$LAN_IP" "$LAN_IP" "$LAN_IP"
