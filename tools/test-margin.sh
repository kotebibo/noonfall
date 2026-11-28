#!/bin/sh
# The Margin Rule's release gate (The Margin Rule, T-010 and T-056): the clear-time bounds M1, M2
# and M3 and the standard pilot's calibration, measured with the reference pilots on the
# Rimehollow benchmark, one class per process in parallel. Writes the clear times into
# docs/vectors/margins.json. Slow (minutes): run before deploying balance data, not every commit.
# Set GODOT_BIN to your Godot 4.7.2 binary, or put it on PATH as "godot". SAMPLES sets how many
# seeded random legal characters each class adds (default 2).
set -e
GODOT_BIN="${GODOT_BIN:-godot}"
SAMPLES="${SAMPLES:-2}"
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root/game"
if [ ! -f .godot/global_script_class_cache.cfg ]; then
  "$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true
fi
tmp="$(mktemp -d "${TMPDIR:-/tmp}/noonfall-margin.XXXXXX")"
pids=""
for cls in vanguard striker ranger mender caster; do
  "$GODOT_BIN" --headless --path . -s res://sim/tests/margin_clear.gd -- --class "$cls" --samples "$SAMPLES" \
      --out "$tmp/$cls.json" > "$tmp/$cls.log" 2>&1 &
  pids="$pids $!"
done
failed=0
for p in $pids; do
  wait "$p" || failed=1
done
cat "$tmp"/*.log | grep -E "margin_clear|SCRIPT ERROR" || true
if grep -q "SCRIPT ERROR" "$tmp"/*.log || [ "$failed" -ne 0 ]; then
  echo "FAILED: a measuring run broke (see above)"
  exit 1
fi
set +e
"$GODOT_BIN" --headless --path . -s res://sim/tests/margin_gate.gd -- --in "$tmp" --out "$root/docs/vectors/margins.json"
status=$?
set -e
rm -rf "$tmp"
exit $status
