// The indexer (C5, T-175): the program's events into the database, a character's history oldest
// first, the epitaph wall (highest level, then the most recent death) with its cause and input
// hash, and a restart that catches up from its cursor with no gap and no double row.
import assert from "node:assert/strict";
import { afterEach, test } from "node:test";
import { openDatabase } from "../../src/db/db.ts";
import { useChain } from "../../src/chain/hooks.ts";
import { ChainIndexer, decodeEvent } from "../../src/chain/indexer.ts";
import { IDL_FEATURES } from "../../src/chain/layout.ts";
import { character, funded, patch, signAndSend, world } from "./helpers.ts";

afterEach(() => useChain(undefined));

async function surrender(w: ReturnType<typeof world>, owner: ReturnType<typeof funded>, asset: string, name: string): Promise<void> {
  const { transaction } = await w.svc.surrenderTransaction(asset, owner.publicKey.toBase58(), name);
  await signAndSend(w.fake, transaction, owner);
}

test("history, the epitaph wall, and a restart that resumes from the cursor with no gap and no double row", async () => {
  const w = world({ ...IDL_FEATURES, m3: true });
  const db = openDatabase(":memory:");
  const indexer = new ChainIndexer(db, () => w.svc);
  const first = funded(w.fake);
  const a = await character(w, first, "alive", "vanguard", "Brannoc");
  patch(w.fake, a, { level: 3 });
  assert.ok(await indexer.sync() > 0);
  const rolled = indexer.history(a).events;
  assert.equal(rolled[0].event, "CharacterRolled");
  assert.deepEqual([(rolled[0].data as { asset: string }).asset, (rolled[0].data as { owner: string }).owner], [a, first.publicKey.toBase58()]);
  await surrender(w, first, a, "Brannoc");
  await indexer.sync();
  assert.equal(indexer.history(a).events.at(-1)!.event, "CharacterDied");
  const wall = indexer.epitaphs().epitaphs;
  assert.equal(wall.length, 1);
  assert.deepEqual([wall[0].asset, wall[0].name, wall[0].class, wall[0].level], [a, "Brannoc", "vanguard", 3]);
  assert.ok(typeof wall[0].cause === "string" && (wall[0].cause as string).length > 0, "the cause is named");
  assert.equal((wall[0].inputHash as string).length, 64, "the input hash, 32 bytes in hex");
  assert.equal(wall[0].diedTs, w.fake.clock);
  // Down for a while: two more deaths happen; the restarted indexer catches up from its cursor.
  const rows = () => Number((db.prepare("SELECT COUNT(*) AS n FROM chain_events").get() as { n: number }).n);
  const before = rows();
  const second = funded(w.fake);
  const b = await character(w, second, "alive", "striker", "Ysolde");
  await surrender(w, second, b, "Ysolde");
  const third = funded(w.fake);
  const c = await character(w, third, "alive", "ranger", "Corwen");
  patch(w.fake, c, { level: 5 });
  await surrender(w, third, c, "Corwen");
  const restarted = new ChainIndexer(db, () => w.svc);
  const caught = await restarted.sync();
  assert.ok(caught > 0);
  assert.equal(await restarted.sync(), 0, "a second round writes nothing");
  const total = rows();
  assert.ok(total > before);
  // No double row: indexing from no cursor at all writes nothing new either (signature and index are unique).
  db.prepare("DELETE FROM chain_index_cursor").run();
  assert.equal(await restarted.sync(), 0);
  assert.equal(rows(), total);
  // The wall: highest level first, then the most recent death; paged by its cursor.
  assert.deepEqual(restarted.epitaphs().epitaphs.map((e) => e.name), ["Corwen", "Brannoc", "Ysolde"]);
  const page = restarted.epitaphs(2);
  assert.deepEqual(page.epitaphs.map((e) => e.name), ["Corwen", "Brannoc"]);
  assert.deepEqual(restarted.epitaphs(2, page.next!).epitaphs.map((e) => e.name), ["Ysolde"]);
  assert.equal(restarted.epitaphs(2, page.next!).next, null);
});

test("an event the server declares no payload for is archived raw", () => {
  const bytes = Buffer.concat([Buffer.from("00112233445566778899", "hex")]);
  assert.deepEqual(decodeEvent(bytes.toString("base64")), { name: "Unknown", data: { raw: "8899" } });
});
