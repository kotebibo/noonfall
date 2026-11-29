// Every program vector family in docs/vectors/chain/ (P2) through fake.ts: the chain lane commits a
// family as it writes the Rust; a server half needs no test file of its own to be checked against it.
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { test } from "node:test";
import { runVectorFamily } from "./vector-runner.ts";

const dir = new URL("../../../docs/vectors/chain/", import.meta.url);
const families = existsSync(dir) ? readdirSync(dir).filter((f) => f.endsWith(".json")).sort() : [];
test("every chain vector family", { skip: families.length === 0 && "the chain lane has not committed docs/vectors/chain/ yet" }, async (t) => {
  for (const file of families) {
    await t.test(file, async (tt) => runVectorFamily(tt, JSON.parse(readFileSync(new URL(file, dir), "utf8"))));
  }
});
