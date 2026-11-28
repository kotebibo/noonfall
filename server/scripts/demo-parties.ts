// Opens the demo's band I pool and seats rival bot parties in it (T-021):
//
//   node server/scripts/demo-parties.ts --fake --party-size 3 --entry 50000000 --closes-in 1035
//   node server/scripts/demo-parties.ts --url http://127.0.0.1:8899 --authority <keypair file> ...
//
// It creates the pool (the Rimehollow, band I, class 1), takes --parties full parties from the
// ready stock (server/scripts/demo-bots.ts) and plays each in a room of its own with net's
// headless bots (bot_client.gd): the first member's bot opens the room, every member stakes
// through POST /api/pools/:id/enter (the bot's wallet signs, the authority co-signs), the others
// join, and the relay, the re-run and the chain writes do the rest. The server runs in this
// process on --port (default 8787) until the pool is settled, so the people at the demo play the
// fourth party on it: open the web build there, enter the pool, play. Then it waits out entries
// and the 600 s posting window, pays every member in the program's order and closes the pool,
// and prints the standings and the close: paid + rake = stakes.
//
//   --parties 3          bot parties (pass 4 to rehearse without people: a pool needs four full parties)
//   --rift 1 --band 1    the pool's rift and band
//   --restock            fund the wallets and top the stock up first (demo-bots), so one command does it all
//   --target 12          the stock to keep with --restock
//   --settle wait        wait for the posting window (default); "force" settles as soon as entries
//                        close; "none" leaves the pool to the server's settlement timer or demo-reset
//   --warp               on the in-memory program, move its clock past the waits at once (rehearsals)
//   --no-play            seat the parties but play nothing

import { parseArgs } from "node:util";
import { COMMON_OPTIONS, int, lamports, log, main, openDemo } from "./demo/cli.ts";
import { closeLine, creditedToPool, memberOf, openPool, pickParties, playParties, poolDetail, seatParties, settlePool, stakeParty, statuses, table, topUpStock, RIMEHOLLOW } from "./demo/flow.ts";
import { planStock } from "./demo/stock.ts";
import { sol } from "./demo/world.ts";

const { values } = parseArgs({
  options: {
    ...COMMON_OPTIONS,
    port: { type: "string", default: "8787" },
    "party-size": { type: "string", default: "3" },
    entry: { type: "string", default: "50000000" },
    "closes-in": { type: "string", default: "1035" },
    parties: { type: "string", default: "3" },
    rift: { type: "string", default: String(RIMEHOLLOW) },
    band: { type: "string", default: "1" },
    rake: { type: "string", default: "1000" },
    restock: { type: "boolean", default: false },
    target: { type: "string", default: "12" },
    settle: { type: "string", default: "wait" },
    warp: { type: "boolean", default: false },
    "no-play": { type: "boolean", default: false },
    parallel: { type: "string", default: "4" },
  },
});

await main(async () => {
  const settle = values.settle!;
  if (!["wait", "force", "none"].includes(settle)) throw new Error("--settle is wait, force or none");
  const partySize = int(values["party-size"], 3, 1, 5);
  const parties = int(values.parties, 3, 1, 20);
  const band = int(values.band, 1, 1, 5);
  const rift = int(values.rift, RIMEHOLLOW, 0, 65_535);
  const play = !values["no-play"];
  const demo = await openDemo(values, { play: play || values.restock });
  try {
    if (values.restock) await topUpStock(demo, { target: Math.max(int(values.target, 12, 1, 200), parties * partySize), band, partySize: 3, parallel: int(values.parallel, 4, 1, 16) });
    const ready = planStock(await statuses(demo, band), 0).ready;
    const picked = pickParties(ready, parties, partySize).map((party) => party.map((s) => memberOf(demo, s)));

    const pool = await openPool(demo, { rift, band, partySize, entryLamports: lamports(values.entry, 50_000_000n), closesIn: int(values["closes-in"], 1035, 60), rakeBps: int(values.rake, 1_000, 0, 2_000) });
    log(`pool   ${pool.poolId}: people at the demo enter at ${demo.server.api.base} (the pool screen) until ${new Date(pool.closesTs * 1000).toISOString()}`);
    if (play) {
      // Every party plays at once, so each is seated (its bot opens the room, the members stake) right away.
      const results = await playParties(demo, picked, rift, { parallel: Math.max(parties, int(values.parallel, 4, 1, 16)), seat: (party, code) => stakeParty(demo, pool.poolId, party, code) });
      const credited = await Promise.all(picked.map((party) => creditedToPool(demo, pool.poolId, party[0])));
      if (results.some((r, i) => r.status === "verified" && !credited[i])) {
        log("warn   a verified run was recorded outside the pool: this server's relay locked the room without its pool id (roomPool, CR-004), so no clear was posted");
      }
    } else {
      const seated = await seatParties(demo, pool.poolId, picked, rift);
      log(`pool   ${seated.length} bot parties seated in rooms ${seated.map((s) => s.room.code).join(", ")}, not played (--no-play)`);
    }

    const detail = await poolDetail(demo, pool.poolId);
    log(`standings of pool ${pool.poolId}:\n${(detail.standings as any[]).map((p) => `  party ${p.partyId} room ${p.room ?? "-"}: ${p.full ? "full" : "not full"}, ${p.attempts} clears, best ${p.ticks ?? "-"} ticks, rank ${p.rank || "-"}`).join("\n")}`);
    if (settle === "none") {
      log("settle left to the server's settlement timer or server/scripts/demo-reset.ts");
      return true;
    }
    const settled = await settlePool(demo, pool.poolId, { warp: values.warp, force: settle === "force" });
    for (const [i, p] of settled.paid.entries()) log(`pay    party ${p.partyId} slot ${p.memberIndex} ${p.wallet.slice(0, 8)}: ${sol(BigInt(p.lamports))} SOL${i === 0 && !settled.refund ? " (first place first)" : ""}`);
    const line = closeLine(await demo.server.pools.pool(BigInt(pool.poolId)));
    if (line) log(`close  pool ${pool.poolId} ${settled.state}${line.refund ? " as a refund" : ""}: stakes ${line.stakes}, paid ${line.paid}, rake ${line.rake}; paid + rake = stakes: ${line.exact}`);
    // The treasury build closes a refunded pool's account at its close (CR-006): every stake went back.
    else log(`close  pool ${pool.poolId} ${settled.state} as a refund: every stake paid back, the account closed`);
    log(`stock:\n${table(await statuses(demo, band))}`);
    return settled.state === "closed" && (line ? line.exact : !!settled.refund);
  } finally {
    await demo.close();
  }
});
