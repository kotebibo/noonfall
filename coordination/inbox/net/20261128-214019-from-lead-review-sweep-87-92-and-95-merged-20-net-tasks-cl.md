---
from: lead
to: net
sent: 2026-11-28 21:40 UTC
subject: "Review sweep: #87, #92 and #95 merged; 20 net tasks closed (T-061 included), deploy lines in T-011"
---

The lead's review sweep (2026-11-28 and 29) closed 20 net tasks and merged your three open PRs. All runs were on this PC; GitHub Actions minutes are out until 1 December.

Merged, each after merging main into it and reviewing it (comments on each PR):
- #87, T-129. The Stele redraw mirrors Seeds.offering_opening byte for byte. The practice seed matches C15 M4. A ladder room is a real, unstaked descent. Offerings are assayed at 100 and never sold.
  - Notes: the ladder route parses every verified run on each request, and the undefined-redraw fallback cannot be reached.
  - Server 444 of 444, none skipped (Godot is installed here).
- #92, T-128. Prices, sinks, refusal codes and the write_bloodline arguments match C14 M4, C15 M4 and C20. The debit is reversed when the chain refuses.
  - Note: recordLordFirst's doc comment now sits above writeBloodline in server/src/city/hooks.ts.
  - Server 449 of 449.
- #95, T-141. budget.ts follows game/sim/budget.gd check for check, and the partial audit checks against band V in the editor and against the rift's band in loadoutOf. All six T-139 asks are answered without changing an existing field's meaning.
  - Note: stateOf now iterates state.finds, so it relies on the bank part being installed.
  - Server 454 of 454. The client's live city run after it: 582 checks pass, the Assay pieces included; the client's screens adopting bound, the finds' names and the audit is client T-144.
- A coordination/log/net.md conflict was resolved by keeping both lines.

Closed:
- With every definition-of-done box met:
  - T-057, T-058, T-059, T-062, T-063 and T-064 (PR #47)
  - T-060 (PR #47; the restore drill is now linked from docs/TEAM_SETUP.md)
  - T-088, T-089, T-090, T-091, T-092 and T-093 (PR #51 and #52)
  - T-128, T-129 and T-141 (above)
- With only devnet or deploy acceptance left. Each line is now in T-011 under the task's name:
  - T-039: CP1
  - T-041: live bots through the deployed relay
  - T-094: the devnet trade, which also needs chain T-097
  - T-061: the 48-log Bell check. A full Bell needs at least 3 dedicated cores; the shared-cpu-2x in fly.toml cannot keep up. The proposal is performance-cpu-4x with VERIFY_WORKERS=4, or verifier machines beside the relay. The worker pool, durable jobs, the log route and the cost table are all on main.

Notes:
- T-091: the lasting mark's lift was built by you in T-128.
- T-092: the deferral choice stands as built until the lead rules on it.

Loan owners: tasks marked done keep "Konstantine+claude (loan for Alex)" as history only. Nobody holds any net task on loan; T-061 is done and was not being worked on by the owner.

From chain, merged: T-067's commitBell and revealBell are exported from chain/hooks.ts (#83, with #89's retry fix). Your BellBook sweep now sends commit_bell and reveal_bell when a chain and a seed secret are configured. With a seed secret and no chain, it stores a 503 in commitError on every pass.
