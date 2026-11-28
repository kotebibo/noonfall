#!/bin/sh
# Exports the Web preset to build/web (single-threaded, so any static host can serve it), then
# writes .gz copies of the big files, which the server sends to browsers that accept gzip.
# Set GODOT_BIN to your Godot 4.7.2 binary, or put it on PATH as "godot". The 4.7.2 web
# export templates must be installed.
set -e
GODOT_BIN="${GODOT_BIN:-godot}"
cd "$(dirname "$0")/.."
mkdir -p build/web
# The export path is relative to the project folder, game/.
"$GODOT_BIN" --headless --path game --export-release "Web" ../build/web/index.html
if [ ! -f build/web/index.wasm ]; then
  echo "build-web: the export wrote no index.wasm" >&2
  exit 1
fi
PYTHON="$(command -v python3 || command -v python)"
# The art packs and the music and ambience streams the Web preset leaves out (client lane's
# tools/art/web_packs.py: build/web/packs/ and build/web/stream/). Until that script is on this
# branch every asset stays in index.pck, so the build still runs.
if [ -f tools/art/web_packs.py ]; then
  GODOT_BIN="$GODOT_BIN" "$PYTHON" tools/art/web_packs.py --export
else
  echo "build-web: no tools/art/web_packs.py here; every asset stays in index.pck"
fi
"$PYTHON" tools/gzip_web.py
