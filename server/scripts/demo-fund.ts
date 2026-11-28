// Funds the demo's bot wallets (T-021): every wallet of the stock below --min is topped up to
// --to, by an airdrop on the in-memory program and a local validator (a transfer from the
// authority on devnet, which needs --yes-devnet and is deferred by the owner).
//
//   node server/scripts/demo-fund.ts --fake [--wallets 12] [--min 0.2] [--to 0.5]
//   node server/scripts/demo-fund.ts --url http://127.0.0.1:8899 --authority <keypair file>
//
// --wallets N makes sure the stock has at least N wallets (new keypair files in <dir>/wallets/).
// The other options are those of server/scripts/demo/cli.ts.

import { parseArgs } from "node:util";
import { COMMON_OPTIONS, int, lamports, log, main, openDemo } from "./demo/cli.ts";
import { DEFAULT_FUND, fundStock } from "./demo/flow.ts";
import { sol } from "./demo/world.ts";

const { values } = parseArgs({ options: { ...COMMON_OPTIONS, wallets: { type: "string" }, min: { type: "string" }, to: { type: "string" } } });

await main(async () => {
  const demo = await openDemo(values);
  try {
    const want = int(values.wallets, 0, 0, 500);
    while (demo.stock.active().length < want) log(`add    ${demo.stock.add().name}`);
    const to = lamports(values.to, DEFAULT_FUND.to);
    const min = lamports(values.min, to < DEFAULT_FUND.min ? to : DEFAULT_FUND.min);
    const rows = await fundStock(demo, { min, to });
    for (const r of rows) log(`wallet ${r.name}: ${sol(r.after)} SOL`);
    log(`${rows.length} wallets, ${rows.filter((r) => r.after >= min).length} at ${sol(min)} SOL or more`);
    return rows.every((r) => r.after >= min);
  } finally {
    await demo.close();
  }
});
