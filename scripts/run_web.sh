#!/usr/bin/env bash
# 앱을 Chrome에서 실행한다. 로컬 TUS 서버가 꺼져 있으면 함께 켜고, 끝날 때 끈다.
# 인자는 flutter run에 그대로 넘긴다.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f .env ] || cp .env.example .env
if ! curl -s -m 2 -o /dev/null http://localhost:1080/health; then
  python3 scripts/tus_server/server.py --port 1080 >/dev/null &
  server_pid=$!
  trap 'kill "$server_pid" 2>/dev/null || true' EXIT
fi
flutter run -d chrome --web-hostname localhost --web-port 8090 "$@"
