#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
LAN_IP="$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for (i=1; i<=NF; i++) if ($i == "src") {print $(i+1); exit}}')"
[ -n "$LAN_IP" ] || { echo 'Could not detect the Wi-Fi IPv4 address.'; exit 1; }
API_BASE_URL="http://$LAN_IP:8004"
mkdir -p "$ROOT/.run"

# Rebuild the Flutter app whenever the Wi-Fi network changes its LAN address.
if [ ! -f frontend/build/web/main.dart.js ] || ! grep -Fq "$API_BASE_URL" frontend/build/web/main.dart.js; then
  echo "Network address changed or web build is stale. Rebuilding for $LAN_IP..."
  (cd frontend && flutter build web --release --no-wasm-dry-run --dart-define="API_BASE=$API_BASE_URL")
fi

# Add this Wi-Fi address to CORS without removing previously trusted origins.
CORS_CHANGED="$(LAN_IP="$LAN_IP" python3 - <<'PY'
import os
from pathlib import Path
p = Path('backend/.env')
lines = p.read_text().splitlines()
prefix = 'CORS_ORIGINS='
origin = f"http://{os.environ['LAN_IP']}:5050"
for i, line in enumerate(lines):
    if line.startswith(prefix):
        values = [v.strip() for v in line[len(prefix):].split(',') if v.strip()]
        if origin in values:
            print('0')
            raise SystemExit
        values.append(origin)
        lines[i] = prefix + ','.join(values)
        p.write_text('\n'.join(lines) + '\n')
        print('1')
        raise SystemExit
lines.append(prefix + origin)
p.write_text('\n'.join(lines) + '\n')
print('1')
PY
)"

API_URL="http://127.0.0.1:8004/health"
WEB_URL="http://127.0.0.1:5050/"
if [ "$CORS_CHANGED" = "1" ] && curl -fsS "$API_URL" >/dev/null 2>&1; then
  echo 'CORS configuration changed; restarting only the FastAPI process (PostgreSQL is untouched).'
  API_PID="$(ss -ltnp 'sport = :8004' 2>/dev/null | grep -o 'pid=[0-9]*' | head -1 | cut -d= -f2 || true)"
  [ -z "$API_PID" ] || kill "$API_PID"
  for _ in {1..20}; do curl -fsS "$API_URL" >/dev/null 2>&1 || break; sleep 0.5; done
fi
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
