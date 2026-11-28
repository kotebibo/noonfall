#!/bin/sh
# Runs the simulation test suite headless. Set GODOT_BIN to your Godot 4.7.2 binary,
# or put it on PATH as "godot".
set -e
GODOT_BIN="${GODOT_BIN:-godot}"
cd "$(dirname "$0")/../game"
if [ ! -f .godot/global_script_class_cache.cfg ]; then
  "$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true
fi
# A runtime error inside a test that already ran some checks can still end in ALL SIM TESTS
# PASSED, so any printed SCRIPT ERROR fails the run (lead, at sim's request, 2026-11-28).
log="${TMPDIR:-/tmp}/noonfall-test-sim.$$.log"
set +e
"$GODOT_BIN" --headless --path . -s res://sim/tests/run_all.gd > "$log" 2>&1
status=$?
set -e
cat "$log"
if grep -q "SCRIPT ERROR" "$log"; then
  rm -f "$log"
  echo "FAILED: a SCRIPT ERROR was printed (see above)"
  exit 1
fi
rm -f "$log"
exit $status
