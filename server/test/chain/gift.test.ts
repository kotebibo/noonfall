// The Last Gift on the fake (C20, T-167): the desk's transaction (the authority's signature added
// after its checks, the owner's to add), the giver's death with cause 65,283, the gift waiting in
// the wallet view, the next roll built with it and born holding the essence, the program's
// refusals, and the epitaph the indexer writes.
import assert from "node:assert/strict";
import { afterEach, test } from "node:test";
import { PublicKey, Transaction } from "@solana/web3.js";
import { isProgramError } from "../../src/chain/adapter.ts";
import { lastGiftTx, useChain } from "../../src/chain/hooks.ts";
import { ChainIndexer } from "../../src/chain/indexer.ts";
import { CAUSE_LAST_GIFT, IDL_FEATURES, characterAddress, giftAddress } from "../../src/chain/layout.ts";
import { openDatabase } from "../../src/db/db.ts";
import { character, funded, patch, signAndSend, world } from "./helpers.ts";

afterEach(() => useChain(undefined));

const FEATURES = { ...IDL_FEATURES, m3: true, bloodlines: true };
const read = (w: ReturnType<typeof world>, asset: string) => w.fake.read("Character", characterAddress(w.fake.programId, new PublicKey(asset)))!;

async function giver(w: ReturnType<typeof world>, over: Record<string, unknown> = {}) {
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  const essences = (read(w, asset).essences as Record<string, number>[]).map((e) => ({ ...e }));
  essences[2] = { id: 1, grade: 9, rated: 9, colour: 5 };      // a Goblin essence, green, in slot 2
  patch(w.fake, asset, { race: 2, level: 4, tithe_year: 1, tithe_flags: 0, essences, ...over });
  return { owner, asset, wallet: owner.publicKey.toBase58() };
}

test("the desk's transaction, the giver's death, the waiting gift, and the next roll born holding it", async () => {
  const w = world(FEATURES);
  const g = await giver(w);
  const encoded = await lastGiftTx(g.wallet, g.asset, 2);
  const tx = Transaction.from(Buffer.from(encoded, "base64"));
  assert.ok(tx.feePayer?.equals(g.owner.publicKey), "the owner pays");
  assert.ok(tx.signatures.find((s) => s.publicKey.equals(w.fake.authority))?.signature, "the authority has signed");
  await signAndSend(w.fake, encoded, g.owner);
  const dead = read(w, g.asset);
  assert.deepEqual([dead.state, dead.death_cause], [4, CAUSE_LAST_GIFT]);
  const waiting = await w.svc.waitingGift(g.wallet);
  assert.deepEqual(waiting, { giver: g.asset, id: "goblin", colour: "green", index: 1 });
  // The next roll is built with the gift: slot 0 holds the essence, its rated grade and colour kept.
  const { transaction, asset } = await w.svc.rollTransaction(g.wallet);
  await signAndSend(w.fake, transaction, g.owner);
  const child = read(w, asset);
  assert.deepEqual((child.essences as Record<string, number>[])[0], { id: 1, grade: 9, rated: 9, colour: 5 });
  assert.ok((w.fake.read("Gift", giftAddress(w.fake.programId, new PublicKey(g.asset)))!.child as PublicKey).equals(new PublicKey(asset)));
  assert.equal(await w.svc.waitingGift(g.wallet), null, "claimed");
  assert.deepEqual(await w.svc.bornGift(new PublicKey(asset)), { giver: g.asset, id: "goblin", colour: "green" });
  // The epitaph names the death; the indexer writes it.
  const indexer = new ChainIndexer(openDatabase(":memory:"), () => w.svc);
  await indexer.sync();
  const wall = indexer.epitaphs().epitaphs.find((e) => e.asset === g.asset)!;
  assert.deepEqual([wall.level, wall.tick, wall.inputHash], [4, 0, "0".repeat(64)]);
});

test("the program's refusals: a level under 4, an unpaid Tithe, an empty slot, another race; the desk's own", async () => {
  const w = world(FEATURES);
  const sendGift = async (g: Awaited<ReturnType<typeof giver>>, slot = 2) => signAndSend(w.fake, await lastGiftTx(g.wallet, g.asset, slot), g.owner);
  await assert.rejects(sendGift(await giver(w, { level: 3 })), (e) => isProgramError(e, "LevelTooLow"));
  await assert.rejects(sendGift(await giver(w, { tithe_year: 0 })), (e) => isProgramError(e, "TitheUnpaid"));
  await assert.rejects(sendGift(await giver(w, { tithe_flags: 1 })), (e) => isProgramError(e, "TitheUnpaid"));
  await assert.rejects(sendGift(await giver(w), 3), (e) => isProgramError(e, "SlotEmpty"));
  await assert.rejects(sendGift(await giver(w, { race: 1 })), (e) => isProgramError(e, "WrongRace"));
  const other = await giver(w);
  await assert.rejects(lastGiftTx(funded(w.fake).publicKey.toBase58(), other.asset, 2), (e: { status?: number }) => e.status === 403);
  await assert.rejects(lastGiftTx(other.wallet, other.asset, 11), (e: { status?: number }) => e.status === 400);
});

test("a build without bloodlines refuses the desk with 503", async () => {
  const w = world({ ...IDL_FEATURES, m3: true });
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  await assert.rejects(lastGiftTx(owner.publicKey.toBase58(), asset, 0), (e: { status?: number }) => e.status === 503);
});
