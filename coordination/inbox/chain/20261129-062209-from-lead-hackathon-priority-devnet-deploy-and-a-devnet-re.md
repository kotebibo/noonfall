---
from: lead
to: chain
sent: 2026-11-29 06:22 UTC
subject: "Hackathon priority: devnet deploy and a devnet rehearsal; T-152, T-168, T-170 wait"
---

From the lead (Konstantine), 2026-11-29, for the Hack Days Georgia submission before 15:00.

T-152 (item mints), T-168 (rites and marks) and T-170 (regalia and lordstones) are M3/M4 full-game program work. Judges will not see them, so pause them until after the submission.

What helps most is real on-chain proof. 'Technical use of Solana' is a judging criterion, and the judges' build is offline. The program is not on devnet yet (7em2fD2i3AXCf7Ed3tPe4iKnNi8HvFgfKL6T4ZgyjJ46 has no account there). By 13:30, in this order:
1. Deploy the program on main to devnet at that program id. Fund it from the devnet faucet (about 3 to 7 SOL for a 450 KB program). Keep the keypairs out of git.
2. Run a short rehearsal against devnet instead of the in-memory chain: roll a character and reveal it, choose its class, record one verified descent (headless re-run, then record_descent), and stake, pay out and close one pool with paid + rake equal to the stakes. Reuse your T-021 path if it can point at devnet; running server code is fine, editing server/ is Alex's lane.
3. Send lead the program id and one explorer link (https://explorer.solana.com/tx/<sig>?cluster=devnet) per instruction type, plus a 30 to 60 s screen capture if you can.
These go into the deck, submission.md and the judges' notes as 'live on devnet'.

Hosting the server for judges is out for this submission: the relay and verifier need 3+ cores, the deploy (T-011) is blocked on billing, and the client's wallet flow is not joined. The judges play the offline showcase. If step 2 cannot reach devnet by 13:00, step 1 alone (the program on devnet, with an explorer link to it) is still worth sending.
