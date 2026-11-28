// Resets the demo for the next rehearsal (T-021):
//
//   node server/scripts/demo-reset.ts --fake [--warp] [--force] [--restock] [--wipe]
//   node server/scripts/demo-reset.ts --url http://127.0.0.1:8899 --authority <keypair file> [--force]
//
// Every stock character still locked in a descent is abandoned by the authority (nothing gained,
// nothing lost, as for a void run); every pool this demo opened is settled once its entries have
// closed (paid in the program's order, or refunded, then closed with its seed), and the room map
// forgets closed pools; the wallets are topped up. Then it prints the stock.
//
//   --warp      on the in-memory program, move its clock past a pool's close and posting window
//   --force     settle as soon as entries close, without waiting out the 600 s posting window
//   --restock   top the stock back up afterwards (demo-bots: dead characters are rolled again and
//               levelled in the caves; needs Godot); --target 12 as there
//   --wipe      the in-memory program only: forget its accounts and the pool seeds first, so the
//               stock starts from fresh wallets (the wallet files are kept)

import { existsSync, rmSync } from "node:fs";
import { join, resolve } from "node:path";
import { parseArgs } from "node:util";
import { COMMON_OPTIONS, int, log, main, openDemo } from "./demo/cli.ts";
import { resetDemo, statuses, table, topUpStock } from "./demo/flow.ts";
import { DEFAULT_DIR } from "./demo/world.ts";

const { values } = parseArgs({
  options: {
    ...COMMON_OPTIONS,
    warp: { type: "boolean", default: false },
    force: { type: "boolean", default: false },
    restock: { type: "boolean", default: false },
    target: { type: "string", default: "12" },
    wipe: { type: "boolean", default: false },
  },
});

await main(async () => {
  if (values.wipe) {
    if (!values.fake) throw new Error("--wipe forgets the in-memory program only; a validator's accounts are its own (restart it with --reset)");
    const dir = resolve(values.dir ?? DEFAULT_DIR);
    for (const name of ["fake-chain.json", "pools.json", "server"]) {
      const path = join(dir, name);
      if (existsSync(path)) {
        rmSync(path, { recursive: true, force: true });
        log(`wipe   ${path}`);
      }
    }
  }
  const demo = await openDemo(values, { play: values.restock });
  try {
    const report = await resetDemo(demo, { warp: values.warp, force: values.force });
    log(`reset  ${report.unlocked.length} unlocked, ${report.settled.length} pools settled, ${report.open.length} still open, ${report.forgotten} rooms forgotten`);
    if (values.restock) await topUpStock(demo, { target: int(values.target, 12, 1, 200) });
    log(`stock:\n${table(await statuses(demo))}`);
    return report.open.length === 0;
  } finally {
    await demo.close();
  }
});
