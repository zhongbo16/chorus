#!/usr/bin/env bash
# Regenerate nanbu_ch0.json from the prototype sources. Needs node (>=18) and python3. No network, no packages.
# usage: tools/run_extract.sh [CHORUS_ROOT] [OUT_DIR]
set -euo pipefail
ROOT="${1:-/mnt/user-data/uploads/chorus}"
OUT="${2:-$(cd "$(dirname "$0")/.." && pwd)}"
TOOLS="$(cd "$(dirname "$0")" && pwd)"
TMP="$(mktemp -d)"
mkdir -p "$TMP/src"
cp "$TOOLS"/three.mjs "$TOOLS"/physics.mjs "$TOOLS"/textures.mjs "$TOOLS"/dump.mjs "$TMP/src/"
# copy of world.js with its three imports pointed at the recording mocks (the original is never modified)
sed "s#from 'three'#from './three.mjs'#; s#from './physics.js'#from './physics.mjs'#; s#from './textures.js'#from './textures.mjs'#" "$ROOT/src/world.js" > "$TMP/src/world.js"
node "$TMP/src/dump.mjs" "$TMP/raw.json"
python3 "$TOOLS/build_layout.py" "$TMP/raw.json" "$ROOT" "$OUT/nanbu_ch0.json"
rm -rf "$TMP"
