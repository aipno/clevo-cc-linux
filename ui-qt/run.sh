#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

build="${CLEVO_CC_UI_BUILD:-build}"
cmake -S . -B "$build" -DCMAKE_BUILD_TYPE=Release
cmake --build "$build" -j "${JOBS:-$(nproc)}"

exec "$build/clevo-cc-ui" "$@"
