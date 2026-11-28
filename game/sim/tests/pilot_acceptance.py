"""Replay T-029's reference parties. Run from any directory with Python 3 and GODOT_BIN set."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory


GAME = Path(__file__).resolve().parents[2]
LESSONS = {"goblin", "goblin_slinger", "razorhound"}


def godot(binary, script, *args):
    result = subprocess.run(
        [binary, "--headless", "--path", str(GAME), "-s", "res://sim/" + script, "--", *map(str, args)],
        capture_output=True, text=True, check=True,
    )
    if "SCRIPT ERROR:" in result.stderr:
        raise RuntimeError(result.stderr)
    return result.stdout


LEAD = 0


def run(binary, seed, floor, patience):
    with TemporaryDirectory() as directory:
        base = Path(directory) / "run"
        mode = ["--never-dodges"] if patience < 0 else ["--patience", patience]
        if floor == 2:
            mode.append("--fresh")
        if LEAD:
            mode += ["--lead", LEAD]
        summary = godot(binary, "pilot_run.gd", "--rift", floor, "--seed", seed, "--out", base, *mode)
        result_path = base.with_suffix(".json")
        godot(binary, "resim.gd", "--in", base.with_suffix(".nfl"), "--sheets",
              base.with_suffix(".sheets.json"), "--out", result_path)
        result = json.loads(result_path.read_text(encoding="utf-8"))
        state = re.search(r"\bstate=([0-9a-f]+)", summary)
        if state is None or not result["stateHash"].startswith(state[1]):
            raise ValueError(f"Replay mismatch for floor {floor}, seed {seed}, patience {patience}")
        return result


def caves(binary, seed):
    result = run(binary, seed, 2, 0)
    party = result["delvers"]
    passed = len(party) == 3 and result["outcome"] == "timeout" and all(
        player["alive"] and LESSONS.issubset(player["firstKills"]) for player in party
    )
    print(f"Caves {seed}: {result['outcome']}, lessons {[p['firstKills'] for p in party]}, "
          f"survivors {sum(p['alive'] for p in party)}/3", flush=True)
    return passed


def rimehollow(binary, seed):
    ticks = []
    for patience in (0, 6, 12):
        result = run(binary, seed, 1, patience)
        ticks.append(result["clearTick"] if result["outcome"] == "clear" else 0)
    never = run(binary, seed, 1, -1)
    passed = (min(ticks) > 0 and ticks[1] - ticks[0] >= 300 and ticks[2] - ticks[1] >= 300
              and never["outcome"] in {"wipe", "enrage"})
    print(f"Rimehollow {seed}: clear ticks {ticks}, never-dodges {never['outcome']}", flush=True)
    print(f"| {seed} | {ticks[0]} | {ticks[1]} | {ticks[2]} | {never['outcome']} at {never['ticks']} | "
          f"{'pass' if passed else 'FAIL'} |", flush=True)
    return passed


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    parser.add_argument("--floor", choices=("caves", "rimehollow", "both"), default="both")
    parser.add_argument("--seeds", type=int, nargs="+", default=range(1, 11))
    parser.add_argument("--lead", type=int, default=0, help="input delay in ticks (Pilot.decide lead_ticks)")
    args = parser.parse_args()
    LEAD = args.lead
    failures = 0
    for seed in args.seeds:
        if args.floor in ("caves", "both"):
            failures += not caves(args.godot, seed)
        if args.floor in ("rimehollow", "both"):
            failures += not rimehollow(args.godot, seed)
    raise SystemExit(1 if failures else 0)
