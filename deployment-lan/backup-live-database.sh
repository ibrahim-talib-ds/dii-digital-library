#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/backend"
.venv/bin/python - <<'PY'
from app.config import settings
from sqlalchemy.engine import make_url
import os, subprocess, pathlib, datetime
u=make_url(settings.database_url)
if not u.password or not u.database:
    raise SystemExit('DATABASE_URL is missing credentials/database; backup not attempted.')
env=os.environ.copy(); env['PGPASSWORD']=u.password
out=pathlib.Path('../backups')/('dii-library-live-'+datetime.datetime.now().strftime('%Y%m%d-%H%M%S')+'.dump')
out.parent.mkdir(parents=True,exist_ok=True)
cmd=['pg_dump','-Fc','-h',u.host or 'localhost','-p',str(u.port or 5432),'-U',u.username or 'postgres','-d',u.database,'-f',str(out)]
r=subprocess.run(cmd,env=env,capture_output=True,text=True)
if r.returncode:
    out.unlink(missing_ok=True); print(r.stderr); raise SystemExit(r.returncode)
out.chmod(0o600)
restore='/usr/lib/postgresql/17/bin/pg_restore'
if not pathlib.Path(restore).exists(): restore='pg_restore'
check=subprocess.run([restore,'--list',str(out)],capture_output=True,text=True)
if check.returncode:
    out.unlink(missing_ok=True); print(check.stderr); raise SystemExit(check.returncode)
print(f'Backup created and archive-validated: {out.resolve()} ({out.stat().st_size} bytes)')
PY
