#!/bin/sh
# Rebuild preview PNGs from the addon's own frames. Safe to re-run after a version bump.
set -e
HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$HERE/../.." && pwd)
OUT=${1:-"$ROOT/docs/screenshots"}
lua5.1 "$HERE/dump.lua" "$HERE/dump.json"
node "$HERE/render.mjs" "$HERE/dump.json" "$OUT"
python3 "$HERE/optimize.py" "$OUT"
python3 "$HERE/check.py" "$OUT"
echo "preview renders in $OUT"
