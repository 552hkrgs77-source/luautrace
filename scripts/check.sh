#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
LUAU="${LUAU:-luau}"
ANALYZE="${LUAU_ANALYZE:-luau-analyze}"
"$ANALYZE" src/*.luau examples/*.luau tests/*.luau
"$LUAU" tests/run.luau
"$LUAU" examples/demo.luau
