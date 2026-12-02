#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
for name in web api; do
  file="$ROOT/.run/$name.pid"
  if [ -f "$file" ]; then
    pid="$(cat "$file")"
    if kill -0 "$pid" 2>/dev/null; then kill "$pid" && echo "Stopped $name process ($pid)."; fi
    rm -f "$file"
  else
    echo "$name was not started by this script; leaving it untouched."
  fi
done
