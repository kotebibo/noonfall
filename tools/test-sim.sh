#!/bin/sh
# Runs the simulation test suite headless. Set GODOT_BIN to your Godot 4.7.2 binary,
# or put it on PATH as "godot".
set -e
GODOT_BIN="${GODOT_BIN:-godot}"
cd "$(dirname "$0")/../game"
if [ ! -f .godot/global_script_class_cache.cfg ]; then
  "$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true
fi
exec "$GODOT_BIN" --headless --path . -s res://sim/tests/run_all.gd
