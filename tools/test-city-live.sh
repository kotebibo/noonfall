#!/bin/sh
# The city screens against net's real city server (T-139), headless: starts the live server
# harness (game/scenes/city/tests/live_server.mts: the server on the chain's in-memory program,
# on a port of its own) and drives every city flow and page through it, then stops it.
# Needs `pnpm install` once, Node 24+ (NODE_BIN or PATH) and Godot 4.7.2 (GODOT_BIN or "godot").
set -e
GODOT_BIN="${GODOT_BIN:-godot}"
NODE_BIN="${NODE_BIN:-$(command -v node)}"
cd "$(dirname "$0")/../game"
if [ ! -f .godot/global_script_class_cache.cfg ]; then
  "$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true
fi
set +e
"$GODOT_BIN" --headless --path . -s res://scenes/city/tests/city_live_checks.gd -- --node "$NODE_BIN" "$@"
code=$?
# The party board on the same harness, its clock on a Bell that wakes Morrowgrim (T-014, T-136).
"$GODOT_BIN" --headless --path . -s res://scenes/lobby/tests/lobby_live_checks.gd -- --node "$NODE_BIN" "$@" || exit $?
exit $code
