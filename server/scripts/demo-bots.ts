// Keeps the demo's stock of bot characters at level 2 (T-021): a fresh character is level 1 and
// a band I pool starts at level 2, so each bot earns its level in a real Lantern Caves descent.
//
//   node server/scripts/demo-bots.ts --fake [--target 12] [--party 3] [--rounds 3] [--parallel 4]
//   node server/scripts/demo-bots.ts --url http://127.0.0.1:8899 --authority <keypair file>
//
// For every wallet of the stock (new ones are made until there are --target): roll, the server's
// reveal and the bot's class, all through the C5 routes and signed by the bot's wallet; then the
// bots still at level 1 play the Lantern Caves in parties of --party, through this process's
// server: net's headless game/net/bot_client.gd (T-041) in every slot, the first opening the room
// (--create), the relay plays the run, the headless re-run judges it and record_descent writes it. A
// bot that dies is rolled again in the next round; one that leaves the band is retired and
// replaced. Running it again tops the stock up: dead characters are replaced.
//
// Needs Godot (GODOT_BIN, or the team's D:/dev/tools/godot path). Exits 0 when --target are ready.

import { parseArgs } from "node:util";
import { COMMON_OPTIONS, int, lamports, log, main, openDemo } from "./demo/cli.ts";
import { DEFAULT_FUND, statuses, table, topUpStock } from "./demo/flow.ts";

const { values } = parseArgs({
  options: {
    ...COMMON_OPTIONS,
    target: { type: "string", default: "12" },
    party: { type: "string", default: "3" },
    rounds: { type: "string", default: "3" },
    parallel: { type: "string", default: "4" },
    fund: { type: "string" },
  },
});

await main(async () => {
  const demo = await openDemo(values, { play: true });
  try {
    const target = int(values.target, 12, 1, 200);
    const to = lamports(values.fund, DEFAULT_FUND.to);
    const plan = await topUpStock(demo, {
      target,
      partySize: int(values.party, 3, 1, 5),
      rounds: int(values.rounds, 3, 1, 20),
      parallel: int(values.parallel, 4, 1, 16),
      fund: { min: to < DEFAULT_FUND.min ? to : DEFAULT_FUND.min, to },
    });
    log(`stock:\n${table(await statuses(demo))}`);
    log(`${plan.ready.length} of ${target} ready for band I${plan.ready.length < target ? ": run again to top up" : ""}`);
    return plan.ready.length >= target;
  } finally {
    await demo.close();
  }
});
