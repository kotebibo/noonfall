// The season's Bell reaping (P7, T-173): close_bell for every Bell that is revealed and at least
// BELL_REAP_BELLS (336) Bells old, rent back to the authority. Run it at the end of each season,
// with the server's own environment (NOONFALL_RPC_URL, NOONFALL_PROGRAM_ID,
// NOONFALL_AUTHORITY_KEYPAIR) and NOONFALL_WALLET_RAIL=1 on a build with close_bell:
//
//   node server/scripts/reap-bells.ts
//
// It is safe to rerun: a closed Bell is gone, so a second run closes nothing. Every seed stays
// verifiable: GET /api/bells/:id derives it from the server's secret, and BellClosed logs it.
import { reapSeasonBells } from "../src/chain/hooks.ts";

const result = await reapSeasonBells();
for (const c of result.closed) console.log(`bell ${c.bell}: closed in ${c.signature}`);
console.log(`reaped ${result.closed.length} Bell${result.closed.length === 1 ? "" : "s"}; ${result.kept} kept`);
