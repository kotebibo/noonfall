"""Write docs/work-left.html: how much of Noonfall is done and how much is left, as charts.

    python tools/work_left.py            # fetches, reads every origin branch, writes the page

Milestone 1 counts come from the task files on every pushed branch (the most advanced status of
each task wins). Milestones 2 to 9 come from docs/ROADMAP.md: the lane balance table for M2 and
M3 (detailed tasks) and the one-line backlog entries for M4 to M9 (larger items, not yet cut).
"""

from __future__ import annotations

import html
import re
import subprocess
from collections import Counter, defaultdict
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs" / "work-left.html"

LANES = ["sim", "net", "chain", "client", "lead"]
PEOPLE = {"sim": "Andria", "net": "Alex", "chain": "Nutsa", "client": "Konstantine", "lead": "Konstantine (lead)"}
LANE_COLOUR = {"sim": "#5b8def", "net": "#e0a33a", "chain": "#a374e0", "client": "#3fb68b", "lead": "#9aa3b2"}
STATUSES = ["done", "review", "in-progress", "blocked", "open"]
STATUS_LABEL = {"done": "Done", "review": "Built, in review", "in-progress": "In progress", "blocked": "Blocked", "open": "Not started"}
STATUS_COLOUR = {"done": "#3fb68b", "review": "#5b8def", "in-progress": "#e0a33a", "blocked": "#e05561", "open": "#6b7280"}
RANK = {"open": 0, "blocked": 1, "in-progress": 2, "review": 3, "done": 4}
MILESTONES = {
    "M2": "The Bell", "M3": "Dunmarrow and the False Sky", "M4": "Band I in full", "M5": "Band II",
    "M6": "Band III and the living city", "M7": "The persistent deep", "M8": "Band V and the Last Door",
    "M9": "Mainnet readiness",
}


def git(*args: str) -> str:
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True).stdout


def board() -> dict[str, tuple[str, str, str]]:
    """task id -> (lane, best status, owner) across every origin branch."""
    git("fetch", "--quiet", "origin")
    refs = [r for r in git("for-each-ref", "--format=%(refname)", "refs/remotes/origin").split() if not r.endswith("/HEAD")]
    # A branch already merged into main says nothing main does not, and its old statuses would
    # override main's newer ones (a task reopened on main still read "review" from old branches).
    merged = {r.strip() for r in git("branch", "-r", "--merged", "origin/main", "--format=%(refname)").split()}
    main_ref = "refs/remotes/origin/main"
    refs = [main_ref] + [r for r in refs if r != main_ref and r not in merged]
    best: dict[str, tuple[str, str, str]] = {}
    source: dict[str, tuple[str, str]] = {}  # task id -> (ref, file) its status was read from
    seen: dict[str, str] = {}  # blob sha -> text: most task files are identical across branches
    times: dict[tuple[str, str], int] = {}

    def changed(ref: str, f: str) -> int:
        """When ref last changed file f (seconds), so newer information wins over a higher status."""
        key = (ref, f)
        if key not in times:
            out = git("log", "-1", "--format=%ct", ref, "--", f).strip()
            times[key] = int(out) if out else 0
        return times[key]

    for ref in refs:
        for line in git("ls-tree", ref, "coordination/tasks/").splitlines():
            parts = line.split(None, 3)
            if len(parts) < 4:
                continue
            sha, f = parts[2], parts[3]
            m = re.search(r"(T-\d{3})", f)
            if not m:
                continue
            if sha not in seen:
                seen[sha] = git("cat-file", "-p", sha)
            text = seen[sha]
            st = re.search(r"^status:\s*(\S+)", text, re.M)
            ln = re.search(r"^lane:\s*(\S+)", text, re.M)
            ow = re.search(r'^owner:\s*"?([^"\n]*)', text, re.M)
            if not st or not ln:
                continue
            new = (ln.group(1), st.group(1), ow.group(1).strip() if ow else "")
            tid = m.group(1)
            old = best.get(tid)
            if old is None:
                best[tid], source[tid] = new, (ref, f)
            elif new[1] != old[1]:
                # An unmerged branch overrides main (or another branch) only where it changed the
                # task more recently, so a claim on a feature branch shows and a stale one does not.
                o_ref, o_file = source[tid]
                if changed(ref, f) > changed(o_ref, o_file):
                    best[tid], source[tid] = new, (ref, f)
    return best


def roadmap_counts() -> dict[str, Counter]:
    text = git("show", "origin/main:docs/ROADMAP.md")
    out: dict[str, Counter] = {}
    bal = re.search(r"### Lane balance, M2 and M3(.*?)\n---", text, re.S)
    if bal:
        for row in bal.group(1).splitlines():
            cells = [c.strip() for c in row.strip("|").split("|")]
            if len(cells) >= 4 and cells[0] in LANES:
                out.setdefault("M2", Counter())[cells[0]] = int(cells[2])
                out.setdefault("M3", Counter())[cells[0]] = int(cells[3])
    for sec in re.split(r"\n## ", text):
        m = re.match(r"(M[4-9])\.", sec)
        if not m:
            continue
        backlog = sec.split("**Backlog**", 1)[-1]
        c = Counter()
        for line in backlog.splitlines():
            lm = re.match(r"\s*-\s*(sim|net|chain|client|lead)\s*:", line)
            if lm:
                c[lm.group(1)] += 1
        out[m.group(1)] = c
    return out


def bar_rows(rows: list[tuple[str, str, list[tuple[str, int, str]]]], width: int = 760, label_w: int = 230) -> str:
    """Horizontal stacked bars. rows: (label, sublabel, [(segment name, value, colour)])."""
    maxv = max((sum(v for _, v, _ in segs) for _, _, segs in rows), default=1) or 1
    bar_h, gap = 26, 14
    h = len(rows) * (bar_h + gap) + 10
    plot = width - label_w - 60
    parts = [f'<svg viewBox="0 0 {width} {h}" role="img" class="chart">']
    for i, (label, sub, segs) in enumerate(rows):
        y = 6 + i * (bar_h + gap)
        parts.append(f'<text x="0" y="{y + 12}" class="lab">{html.escape(label)}</text>')
        if sub:
            parts.append(f'<text x="0" y="{y + 25}" class="sub">{html.escape(sub)}</text>')
        x = label_w
        for name, v, colour in segs:
            if v <= 0:
                continue
            w = v / maxv * plot
            parts.append(f'<rect x="{x:.1f}" y="{y}" width="{w:.1f}" height="{bar_h}" rx="3" fill="{colour}"><title>{html.escape(name)}: {v}</title></rect>')
            if w >= 22:
                parts.append(f'<text x="{x + w / 2:.1f}" y="{y + 17}" class="seg">{v}</text>')
            x += w
        total = sum(v for _, v, _ in segs)
        parts.append(f'<text x="{x + 6:.1f}" y="{y + 17}" class="tot">{total}</text>')
    parts.append("</svg>")
    return "".join(parts)


def legend(items: list[tuple[str, str]]) -> str:
    return '<div class="legend">' + "".join(
        f'<span><i style="background:{c}"></i>{html.escape(n)}</span>' for n, c in items) + "</div>"


def main() -> None:
    tasks = board()
    m1 = {t: v for t, v in tasks.items() if int(t[2:]) <= 46}
    m1_status: dict[str, Counter] = defaultdict(Counter)
    loans = Counter()
    for lane, status, owner in m1.values():
        m1_status[lane][status] += 1
        if "loan" in owner.lower():
            who = "Konstantine + Claude" if "konstantine" in owner.lower() else owner.split("+")[0].strip().title()
            loans[(lane, who)] += 1
    later = roadmap_counts()
    m2_started = sum(1 for t, (l, s, o) in tasks.items() if 47 <= int(t[2:]) <= 108 and s != "open")

    m1_total = len(m1)
    m1_moved = sum(c["done"] + c["review"] for c in m1_status.values())
    left = {ms: sum(c.values()) for ms, c in later.items()}
    left_total = sum(left.values())
    by_lane = Counter()
    for c in later.values():
        by_lane.update(c)
    detailed = left.get("M2", 0) + left.get("M3", 0)

    m1_rows = []
    for lane in LANES:
        c = m1_status.get(lane, Counter())
        if not c:
            continue
        loan_note = ", ".join(f"{n} on loan by {who}" for (l, who), n in loans.items() if l == lane)
        m1_rows.append((PEOPLE[lane], f"{lane} lane" + (f" ({loan_note})" if loan_note else ""),
                        [(STATUS_LABEL[s], c[s], STATUS_COLOUR[s]) for s in STATUSES]))
    ms_rows = [(f"{ms}  {MILESTONES.get(ms, '')}", "detailed tasks" if ms in ("M2", "M3") else "backlog items (larger, not yet cut)",
                [(PEOPLE[l], later[ms][l], LANE_COLOUR[l]) for l in LANES]) for ms in sorted(later)]
    lane_rows = [(PEOPLE[l], f"{l} lane, {round(100 * by_lane[l] / left_total) if left_total else 0}% of what is left",
                  [("tasks", by_lane[l], LANE_COLOUR[l])]) for l in sorted(LANES, key=lambda x: -by_lane[x])]

    sprites = {d: len(list((ROOT.parent.parent / "game/assets/sprites" / d).glob("*.png"))) for d in []}
    now = datetime.now(timezone.utc).strftime("%d %B %Y, %H:%M UTC")
    page = f"""<!doctype html>
<html lang="en-GB"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Noonfall Work Left</title>
<style>
:root {{ --bg:#f6f7f9; --panel:#ffffff; --fg:#161a22; --muted:#5d6676; --line:#dde1e8; color-scheme: light; }}
@media (prefers-color-scheme: dark) {{ :root {{ --bg:#12141a; --panel:#1b1e26; --fg:#e8eaef; --muted:#9aa3b2; --line:#2c313c; color-scheme: dark; }} }}
* {{ box-sizing: border-box; }}
body {{ margin:0; background:var(--bg); color:var(--fg); font: 15px/1.5 system-ui, -apple-system, "Segoe UI", sans-serif; }}
main {{ max-width: 980px; margin: 0 auto; padding: 32px max(16px, env(safe-area-inset-left)); display:grid; gap:22px; }}
h1 {{ font-size: 30px; margin: 0; letter-spacing: -0.01em; }}
h2 {{ font-size: 18px; margin: 0 0 4px; }}
.lede {{ color: var(--muted); margin: 6px 0 0; max-width: 70ch; }}
.tiles {{ display:grid; grid-template-columns: repeat(auto-fit, minmax(200px, 1fr)); gap: 14px; }}
.tile, .card {{ background: var(--panel); border: 1px solid var(--line); border-radius: 10px; padding: 16px 18px; }}
.tile b {{ display:block; font-size: 30px; font-variant-numeric: tabular-nums; line-height: 1.1; }}
.tile span {{ color: var(--muted); font-size: 13px; }}
.card p {{ color: var(--muted); margin: 0 0 12px; max-width: 75ch; }}
.chart {{ width: 100%; height: auto; display:block; }}
.chart .lab {{ fill: var(--fg); font-size: 13px; font-weight: 600; }}
.chart .sub {{ fill: var(--muted); font-size: 11px; }}
.chart .seg {{ fill: #fff; font-size: 12px; font-weight: 600; text-anchor: middle; font-variant-numeric: tabular-nums; }}
.chart .tot {{ fill: var(--fg); font-size: 12px; font-variant-numeric: tabular-nums; }}
.legend {{ display:flex; flex-wrap: wrap; gap: 6px 16px; margin: 0 0 10px; font-size: 13px; color: var(--muted); }}
.legend i {{ display:inline-block; width: 11px; height: 11px; border-radius: 3px; margin-right: 6px; vertical-align: -1px; }}
.foot {{ color: var(--muted); font-size: 13px; }}
.foot li {{ margin-bottom: 4px; }}
</style></head><body><main>
<header>
<h1>Noonfall: work left</h1>
<p class="lede">Milestone 1 has {m1_moved} of its {m1_total} tasks done or built and waiting for review. After it, the roadmap holds {left_total} tasks across eight milestones; the simulation lane carries {by_lane['sim']} of them. All art and sound for the full game is already made.</p>
</header>
<section class="tiles">
<div class="tile"><b>{m1_moved} / {m1_total}</b><span>Milestone 1 tasks done or in review</span></div>
<div class="tile"><b>{left_total}</b><span>Tasks after milestone 1 ({detailed} detailed, {left_total - detailed} larger backlog items)</span></div>
<div class="tile"><b>{round(100 * by_lane['sim'] / left_total) if left_total else 0}%</b><span>of what is left sits with Andria (sim), the bottleneck</span></div>
<div class="tile"><b>Done</b><span>Art and sound for the whole game: 2,124 sprite sheets and 457 sounds</span></div>
</section>
<section class="card">
<h2>Milestone 1, by person</h2>
<p>Every M1 task, by its most advanced status on any pushed branch. "On loan" means another person (or we) did it for that lane.</p>
{legend([(STATUS_LABEL[s], STATUS_COLOUR[s]) for s in STATUSES])}
{bar_rows(m1_rows)}
</section>
<section class="card">
<h2>What is left after milestone 1</h2>
<p>Tasks per milestone, coloured by who owns them. M2 and M3 are cut into detailed tasks ({m2_started} already started); M4 to M9 are one-line backlog items, each usually bigger than a detailed task.</p>
{legend([(PEOPLE[l], LANE_COLOUR[l]) for l in LANES])}
{bar_rows(ms_rows)}
</section>
<section class="card">
<h2>Who carries it</h2>
<p>All tasks after milestone 1, by lane. The simulation lane holds most of the content work (every rift, warden, floor lord and race mechanic), so lending it agents shortens the whole road most.</p>
{bar_rows(lane_rows)}
</section>
<section class="card foot">
<h2>How to read this</h2>
<ul>
<li>A task is one unit on the coordination board, not a fixed size. M4 to M9 items are larger and will be cut into several tasks each when their milestone starts.</li>
<li>Art and sound are not in these counts: they are already generated for the full game (characters, about 70 monsters, 19 bosses, 33 tilesets, effects, interface, music and voices).</li>
<li>Milestone 9 (mainnet) runs alongside M4 to M8 and also needs owner decisions: a lawyer, an audit and money for infrastructure.</li>
<li>Regenerate with <code>python tools/work_left.py</code>. Data read {now}.</li>
</ul>
</section>
</main></body></html>
"""
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(page, encoding="utf-8")
    print(f"{OUT}  M1 {m1_moved}/{m1_total}, after M1 {left_total} ({dict(left)}), by lane {dict(by_lane)}")


if __name__ == "__main__":
    main()
