#!/usr/bin/env python3
"""Coordination board for people and AI agents working in this repository.

Everything is a small text file under coordination/, one file per task, message or request,
so that two people (or two agents) almost never edit the same file and git merges stay clean.

    python tools/coord.py board                      what is open, in progress, blocked, done
    python tools/coord.py lanes                      who owns which paths
    python tools/coord.py new --lane sim --title "Goblin behaviour" --touches game/sim/ai.gd
    python tools/coord.py claim T-007 --who "andria+claude"
    python tools/coord.py status T-007 review        open | in-progress | review | blocked | done
    python tools/coord.py done T-007
    python tools/coord.py log sim "Goblin walks and attacks; tests pass" --who "andria+claude"
    python tools/coord.py msg --from sim --to client "New event type: telegraph_start" --body "..."
    python tools/coord.py inbox client               unread messages for a lane (and for 'all')
    python tools/coord.py ack <message file>         mark a message as read
    python tools/coord.py request --from net --contract C4 --title "Add a ping frame" --body "..."
    python tools/coord.py check --lane sim           fail if changed files fall outside the lane
    python tools/coord.py owner game/sim/sim.gd      which lane owns a path

No dependencies beyond Python 3.9+ and git.
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
COORD = ROOT / "coordination"
TASKS = COORD / "tasks"
STATUSES = ["open", "in-progress", "review", "blocked", "done"]


def now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")


def stamp() -> str:
    return datetime.now(timezone.utc).strftime("%Y%m%d-%H%M%S")


def slug(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")[:48]


def lanes() -> dict:
    return json.loads((COORD / "lanes.json").read_text(encoding="utf-8"))


# ------------------------------------------------------------------ task files

def parse(path: Path) -> tuple[dict, str]:
    text = path.read_text(encoding="utf-8")
    m = re.match(r"\A---\n(.*?)\n---\n?(.*)\Z", text, flags=re.S)
    if not m:
        return {}, text
    meta: dict = {}
    for line in m.group(1).splitlines():
        if ":" not in line:
            continue
        key, value = line.split(":", 1)
        value = value.strip()
        if value.startswith("[") and value.endswith("]"):
            meta[key.strip()] = [v.strip().strip("\"'") for v in value[1:-1].split(",") if v.strip()]
        else:
            meta[key.strip()] = value.strip("\"'")
    return meta, m.group(2)


def dump(path: Path, meta: dict, body: str) -> None:
    lines = ["---"]
    for key, value in meta.items():
        if isinstance(value, list):
            lines.append(f"{key}: [{', '.join(value)}]")
        else:
            lines.append(f'{key}: "{value}"' if key in ("title", "owner") else f"{key}: {value}")
    lines.append("---")
    path.write_text("\n".join(lines) + "\n" + body, encoding="utf-8", newline="\n")


def all_tasks() -> list[tuple[Path, dict, str]]:
    out = []
    for p in sorted(TASKS.glob("T-*.md")):
        meta, body = parse(p)
        if meta.get("id"):
            out.append((p, meta, body))
    return out


def find(task_id: str) -> tuple[Path, dict, str]:
    task_id = task_id.upper()
    for p, meta, body in all_tasks():
        if meta["id"] == task_id:
            return p, meta, body
    sys.exit(f"No task {task_id}. Run: python tools/coord.py board")


def overlaps(a: list[str], b: list[str]) -> list[str]:
    hits = []
    for x in a:
        for y in b:
            if x and y and (x.startswith(y) or y.startswith(x)):
                hits.append(x if len(x) >= len(y) else y)
    return sorted(set(hits))


# ------------------------------------------------------------------ commands

def cmd_board(args) -> None:
    tasks = all_tasks()
    if args.lane:
        tasks = [t for t in tasks if t[1].get("lane") == args.lane]
    for status in STATUSES:
        rows = [m for _, m, _ in tasks if m.get("status") == status]
        if status == "done" and not args.all:
            print(f"\nDONE: {len(rows)} (use --all to list)")
            continue
        print(f"\n{status.upper()}: {len(rows)}")
        for m in rows:
            owner = f"  [{m.get('owner')}]" if m.get("owner") else ""
            deps = f"  needs {', '.join(m['depends'])}" if m.get("depends") else ""
            print(f"  {m['id']}  {m.get('lane', '?'):6}  {m.get('title', '')}{owner}{deps}")
    unread = sum(1 for p in (COORD / "inbox").glob("*/*.md"))
    requests = [parse(p)[0] for p in sorted((COORD / "requests").glob("CR-*.md"))]
    open_requests = [r for r in requests if r.get("status") != "closed"]
    print(f"\nUnread messages: {unread}   Open contract requests: {len(open_requests)}")
    for r in open_requests:
        print(f"  {r.get('id')}  {r.get('contract')}  {r.get('title')}  (from {r.get('from')})")


def cmd_lanes(_args) -> None:
    data = lanes()
    for name, lane in data["lanes"].items():
        print(f"\n{name}  ({lane['owner']}): {lane['what']}")
        for p in lane["paths"]:
            print(f"    {p}")
    print("\nopen to all:")
    for p in data["open_to_all"]:
        print(f"    {p}")


def remote_numbers(folder: str, prefix: str) -> list[int]:
    """Numbers already used for <prefix>-NNN files in coordination/<folder>/ on every fetched branch.

    Each branch numbers its own new tasks and requests, so two branches can both make CR-004.
    Fetching first (best effort) and scanning every origin branch makes the next number unique
    across the team. Works offline: it falls back to what was fetched before."""
    try:
        subprocess.run(["git", "fetch", "--quiet", "origin"], cwd=ROOT, capture_output=True, timeout=20)
        refs = subprocess.run(["git", "for-each-ref", "--format=%(refname)", "refs/remotes/origin"],
                              cwd=ROOT, capture_output=True, text=True, timeout=20).stdout.split()
    except (OSError, subprocess.SubprocessError):
        return []
    found: list[int] = []
    pattern = re.compile(rf"{prefix}-(\d{{3}})")
    for ref in refs:
        if ref.endswith("/HEAD"):
            continue
        out = subprocess.run(["git", "ls-tree", "--name-only", ref, f"coordination/{folder}/"],
                             cwd=ROOT, capture_output=True, text=True).stdout
        for line in out.splitlines():
            m = pattern.search(line.rsplit("/", 1)[-1])
            if m:
                found.append(int(m.group(1)))
    return found


def cmd_new(args) -> None:
    if args.lane not in lanes()["lanes"]:
        sys.exit(f"Unknown lane {args.lane}")
    numbers = [int(m["id"][2:]) for _, m, _ in all_tasks()] + remote_numbers("tasks", "T")
    task_id = f"T-{(max(numbers) + 1 if numbers else 1):03d}"
    meta = {
        "id": task_id, "title": args.title, "lane": args.lane, "status": "open", "owner": "",
        "claimed": "", "touches": args.touches or [], "depends": [d.upper() for d in (args.depends or [])],
    }
    body = f"\n## Goal\n\n{args.goal or 'TODO: one or two sentences.'}\n\n## Definition of done\n\n- [ ] {args.done or 'TODO'}\n\n## Notes\n\n"
    path = TASKS / f"{task_id}-{slug(args.title)}.md"
    dump(path, meta, body)
    print(f"Created {path.relative_to(ROOT).as_posix()}")


def cmd_claim(args) -> None:
    path, meta, body = find(args.id)
    if meta.get("status") == "done":
        sys.exit(f"{meta['id']} is already done.")
    if meta.get("owner") and meta["owner"] != args.who and not args.force:
        sys.exit(f"{meta['id']} is claimed by {meta['owner']}. Message them, or use --force if they agreed.")
    for dep in meta.get("depends", []):
        _, dmeta, _ = find(dep)
        if dmeta.get("status") != "done":
            print(f"WARNING: depends on {dep} ({dmeta.get('status')}): {dmeta.get('title')}")
    for _, other, _ in all_tasks():
        if other["id"] != meta["id"] and other.get("status") in ("in-progress", "review"):
            clash = overlaps(meta.get("touches", []), other.get("touches", []))
            if clash:
                print(f"WARNING: {other['id']} ({other.get('owner')}) is working on the same paths: {', '.join(clash)}")
    meta["status"], meta["owner"], meta["claimed"] = "in-progress", args.who, now()
    dump(path, meta, body)
    print(f"{meta['id']} claimed by {args.who}. Suggested branch: {meta.get('lane')}/{meta['id']}-{slug(meta.get('title', ''))[:24]}")


def cmd_status(args) -> None:
    if args.status not in STATUSES:
        sys.exit(f"Status must be one of: {', '.join(STATUSES)}")
    path, meta, body = find(args.id)
    meta["status"] = args.status
    if args.note:
        body = body.rstrip("\n") + f"\n- {now()}: {args.note}\n"
    dump(path, meta, body)
    print(f"{meta['id']} is now {args.status}")


def cmd_log(args) -> None:
    if args.lane not in lanes()["lanes"]:
        sys.exit(f"Unknown lane {args.lane}")
    path = COORD / "log" / f"{args.lane}.md"
    if not path.exists():
        path.write_text(f"# {args.lane} lane log\n\nNewest at the bottom. Only the {args.lane} lane writes here.\n\n", encoding="utf-8", newline="\n")
    with path.open("a", encoding="utf-8", newline="\n") as f:
        f.write(f"- {now()} [{args.who or args.lane}] {args.text}\n")
    print(f"Logged to {path.relative_to(ROOT).as_posix()}")


def cmd_msg(args) -> None:
    targets = lanes()["lanes"].keys() | {"all"}
    if args.to not in targets:
        sys.exit(f"--to must be one of: {', '.join(sorted(targets))}")
    folder = COORD / "inbox" / args.to
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / f"{stamp()}-from-{args.sender}-{slug(args.subject)}.md"
    path.write_text(f"---\nfrom: {args.sender}\nto: {args.to}\nsent: {now()}\nsubject: \"{args.subject}\"\n---\n\n{args.body or args.subject}\n",
                    encoding="utf-8", newline="\n")
    print(f"Message left at {path.relative_to(ROOT).as_posix()}")


def cmd_inbox(args) -> None:
    found = False
    for folder in (args.lane, "all"):
        for p in sorted((COORD / "inbox" / folder).glob("*.md")):
            meta, body = parse(p)
            found = True
            print(f"\n[{folder}] {p.relative_to(ROOT).as_posix()}\n  from {meta.get('from')} at {meta.get('sent')}: {meta.get('subject')}")
            for line in body.strip().splitlines()[:12]:
                print(f"    {line}")
    if not found:
        print("No unread messages.")
    else:
        print("\nMark one as read with: python tools/coord.py ack <file>   (messages to 'all' are acknowledged per lane with --lane)")


def cmd_ack(args) -> None:
    path = (ROOT / args.file).resolve()
    if not path.exists():
        sys.exit(f"No such message: {args.file}")
    if path.parent.name == "all":
        # A broadcast stays put; each lane records that it has read it.
        lane = args.lane or sys.exit("A message to 'all' needs --lane <your lane>")
        with path.open("a", encoding="utf-8", newline="\n") as f:
            f.write(f"\n- read by {lane} at {now()}\n")
        print(f"Recorded that {lane} read it.")
        return
    read = path.parent / "read"
    read.mkdir(exist_ok=True)
    path.rename(read / path.name)
    print("Marked as read.")


def cmd_request(args) -> None:
    folder = COORD / "requests"
    numbers = [int(p.name[3:6]) for p in folder.glob("CR-*.md")] + remote_numbers("requests", "CR")
    rid = f"CR-{(max(numbers) + 1 if numbers else 1):03d}"
    others = [name for name in lanes()["lanes"] if name not in (args.sender, "lead")]
    acks = "\n".join(f"- [ ] {name}" for name in others)
    path = folder / f"{rid}-{slug(args.title)}.md"
    path.write_text(
        f"---\nid: {rid}\ntitle: \"{args.title}\"\nfrom: {args.sender}\ncontract: {args.contract}\nstatus: open\nopened: {now()}\n---\n\n"
        f"## What should change\n\n{args.body or 'TODO'}\n\n## Why\n\nTODO\n\n## Acknowledged by (tick your lane when your side is ready)\n\n{acks}\n\n"
        "When every consuming lane has ticked, the requester changes docs/CONTRACTS.md and the code in one pull request and sets status: closed.\n",
        encoding="utf-8", newline="\n")
    print(f"Opened {path.relative_to(ROOT).as_posix()}")
    for name in others:
        cmd_msg(argparse.Namespace(to=name, sender=args.sender, subject=f"{rid}: {args.title} (contract {args.contract})",
                                   body=f"Please read coordination/requests/{path.name} and tick your lane when ready."))


def owner_of(path: str, data: dict) -> str:
    for prefix in data["open_to_all"]:
        if path.startswith(prefix):
            return "*"
    best, best_len = "unowned", -1
    for name, lane in data["lanes"].items():
        for prefix in lane["paths"]:
            if (path == prefix or path.startswith(prefix)) and len(prefix) > best_len:
                best, best_len = name, len(prefix)
    return best


def cmd_owner(args) -> None:
    print(owner_of(args.path.replace("\\", "/"), lanes()))


def git(*cmd: str) -> list[str]:
    out = subprocess.run(["git", *cmd], cwd=ROOT, capture_output=True, text=True)
    return [line for line in out.stdout.splitlines() if line.strip()]


def cmd_check(args) -> None:
    data = lanes()
    lane = args.lane
    if not lane:
        branch = (git("rev-parse", "--abbrev-ref", "HEAD") or [""])[0]
        lane = branch.split("/")[0] if "/" in branch else ""
    if lane not in data["lanes"]:
        print("No lane given and the branch name does not start with one (sim/, net/, chain/, client/, lead/). Skipping the ownership check.")
        return
    if args.staged:
        files = git("diff", "--cached", "--name-only")
    else:
        files = sorted(set(git("diff", "--name-only", f"{args.base}...HEAD") + git("diff", "--name-only") + git("diff", "--cached", "--name-only")))
    outside = [(f, owner_of(f, data)) for f in files if owner_of(f, data) not in (lane, "*")]
    if outside:
        print(f"These files are outside the {lane} lane:")
        for f, owner in outside:
            print(f"  {f}   (owned by: {owner})")
        print("Ask the owning lane (python tools/coord.py msg ...) or open a request. To commit anyway: git commit --no-verify, and say why in the commit message.")
        sys.exit(1)
    print(f"{len(files)} changed file(s), all inside the {lane} lane.")


def main() -> None:
    ap = argparse.ArgumentParser(description="Coordination board for people and agents.")
    sub = ap.add_subparsers(dest="cmd", required=True)

    p = sub.add_parser("board"); p.add_argument("--lane"); p.add_argument("--all", action="store_true"); p.set_defaults(fn=cmd_board)
    p = sub.add_parser("lanes"); p.set_defaults(fn=cmd_lanes)
    p = sub.add_parser("new"); p.add_argument("--lane", required=True); p.add_argument("--title", required=True)
    p.add_argument("--touches", nargs="*"); p.add_argument("--depends", nargs="*"); p.add_argument("--goal"); p.add_argument("--done")
    p.set_defaults(fn=cmd_new)
    p = sub.add_parser("claim"); p.add_argument("id"); p.add_argument("--who", required=True); p.add_argument("--force", action="store_true"); p.set_defaults(fn=cmd_claim)
    p = sub.add_parser("status"); p.add_argument("id"); p.add_argument("status"); p.add_argument("--note"); p.set_defaults(fn=cmd_status)
    p = sub.add_parser("done"); p.add_argument("id"); p.add_argument("--note"); p.set_defaults(fn=lambda a: cmd_status(argparse.Namespace(id=a.id, status="done", note=a.note)))
    p = sub.add_parser("log"); p.add_argument("lane"); p.add_argument("text"); p.add_argument("--who"); p.set_defaults(fn=cmd_log)
    p = sub.add_parser("msg"); p.add_argument("--from", dest="sender", required=True); p.add_argument("--to", required=True)
    p.add_argument("subject"); p.add_argument("--body"); p.set_defaults(fn=cmd_msg)
    p = sub.add_parser("inbox"); p.add_argument("lane"); p.set_defaults(fn=cmd_inbox)
    p = sub.add_parser("ack"); p.add_argument("file"); p.add_argument("--lane"); p.set_defaults(fn=cmd_ack)
    p = sub.add_parser("request"); p.add_argument("--from", dest="sender", required=True); p.add_argument("--contract", required=True)
    p.add_argument("--title", required=True); p.add_argument("--body"); p.set_defaults(fn=cmd_request)
    p = sub.add_parser("owner"); p.add_argument("path"); p.set_defaults(fn=cmd_owner)
    p = sub.add_parser("check"); p.add_argument("--lane"); p.add_argument("--staged", action="store_true"); p.add_argument("--base", default="main"); p.set_defaults(fn=cmd_check)

    args = ap.parse_args()
    args.fn(args)


if __name__ == "__main__":
    main()
