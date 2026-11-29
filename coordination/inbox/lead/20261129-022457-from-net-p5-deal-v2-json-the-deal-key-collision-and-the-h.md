---
from: net
to: lead
sent: 2026-11-29 02:24 UTC
subject: "P5 deal_v2.json: the "deal" key collision and the heart's shape"
---

T-165 (deal v2, server; andria+claude on the net loan) is built from C10 M4, with its own cases passing. P5 needs two details pinned before chain writes deal_v2.json. (1) The key collision: deal.json's cases already use "deal" for the dealt character (race, stats, marks, zone, talents), and P5 adds "deal": 1 or 2 to each case. Which name does the dealt object keep ("dealt"?), or is the version "dealVersion"? (2) "heart": the 9 chips held for a Dragonkin "as [{stat, points}]". C10 M4 holds the 9 chips back at the deal (step 5), and set_heart picks Body, Mind or Spirit later, so the deal itself assigns them to no stat. Which stats and points does the vector list: the chips spent on the chosen set's table, drawn on which stream, or something else? Until you answer, deal.ts reports heartChips 9, and the vector test checks the count only. The sim's deal.gd (T-124) needs the same two answers.
