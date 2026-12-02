#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
LAN_IP="$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for (i=1; i<=NF; i++) if ($i == "src") {print $(i+1); exit}}')"
[ -n "$LAN_IP" ] || { echo 'Could not detect the Wi-Fi IPv4 address.'; exit 1; }
API_URL="http://127.0.0.1:8004/health"
WEB_URL="http://127.0.0.1:5050/"
mkdir -p "$ROOT/.run"
if curl -fsS "$API_URL" >/dev/null 2>&1; then
  echo 'API already running on port 8004 (existing database connection preserved).'
else
  [ -f backend/.env ] || { echo 'backend/.env is missing; refusing to start without database/JWT configuration.'; exit 1; }
  (cd backend; nohup .venv/bin/uvicorn app.main:app --host 0.0.0.0 --port 8004 --log-level info > /tmp/dii-library-api-8004.log 2>&1 < /dev/null & echo $! > "$ROOT/.run/api.pid")
  for _ in {1..20}; do curl -fsS "$API_URL" >/dev/null 2>&1 && break; sleep 1; done
  curl -fsS "$API_URL" >/dev/null || { echo 'API did not start. See /tmp/dii-library-api-8004.log'; exit 1; }
fi
if curl -fsS "$WEB_URL" >/dev/null 2>&1; then
  echo 'Website already running on port 5050.'
else
  [ -f frontend/build/web/index.html ] || { echo 'Web build missing. Run the Flutter release build first.'; exit 1; }
  (cd frontend; nohup python3 -m http.server 5050 --bind 0.0.0.0 --directory build/web > /tmp/dii-library-web-5050.log 2>&1 < /dev/null & echo $! > "$ROOT/.run/web.pid")
  for _ in {1..10}; do curl -fsS "$WEB_URL" >/dev/null 2>&1 && break; sleep 1; done
  curl -fsS "$WEB_URL" >/dev/null || { echo 'Website did not start. See /tmp/dii-library-web-5050.log'; exit 1; }
fi
printf '\nDII DIGITAL LIBRARY — LAN SERVER READY\nWebsite: http://%s:5050\nAPI health: http://%s:8004/health\nAPI docs: http://%s:8004/docs\n\nKeep this laptop powered on and connected to the same Wi-Fi.\nDo not use Docker Compose for this live database unless you first migrate the database.\n' "$LAN_IP" "$LAN_IP" "$LAN_IP"
