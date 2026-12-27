#!/usr/bin/env bash
# 정적 검사를 하고, 인자로 받은 테스트 경로가 있으면 함께 실행한다.
set -euo pipefail
cd "$(dirname "$0")/.."
dart analyze --fatal-infos lib test
if [ "$#" -gt 0 ]; then
  flutter test "$@"
fi
