// Bloodlines on the fake (C20, C9 M4; T-163): the owner opens the account and sets a Dragonkin's
// heart; the race halls' writeBloodline writes each race's paid steps with the program's checks;
// the view shows blood with rawTicks and beastBells; a descent's sheet carries the whole mechanic,
// and a pool attempt's sheet carries it at the pool's band with dormant stages left out.
import assert from "node:assert/strict";
import { afterEach, test } from "node:test";
import { PublicKey } from "@solana/web3.js";
import { bloodOf, dealtBlood, RAW_MARK_TICKS } from "../../src/chain/bloodline.ts";
import { beginDescent, useChain, writeBloodline } from "../../src/chain/hooks.ts";
import { IDL_FEATURES, bloodlineAddress } from "../../src/chain/layout.ts";
import { character, funded, patch, runId, signAndSend, world } from "./helpers.ts";

afterEach(() => useChain(undefined));

const FEATURES = { ...IDL_FEATURES, m3: true, bloodlines: true, dealV2: true };
const RACE = { barbarian: 2, beastfolk: 4, dragonkin: 6 };

async function delver(w: ReturnType<typeof world>, race: keyof typeof RACE, level = 1) {
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  patch(w.fake, asset, { race: RACE[race], level });
  return { owner, asset, wallet: owner.publicKey.toBase58() };
}
const account = (w: ReturnType<typeof world>, asset: string) => w.fake.read("Bloodline", bloodlineAddress(w.fake.programId, new PublicKey(asset)))!;
const set = (w: ReturnType<typeof world>, asset: string, fields: Record<string, unknown>) =>
  w.fake.write("Bloodline", bloodlineAddress(w.fake.programId, new PublicKey(asset)), { ...account(w, asset), ...fields });

test("a Barbarian: open, the mark stages with their Raw Mark, the branch at stage 3; the view and the capped pool sheet", async () => {
  const w = world(FEATURES);
  const b = await delver(w, "barbarian");
  await signAndSend(w.fake, (await w.svc.openBloodlineTx(b.asset, b.wallet)).transaction, b.owner);
  await assert.rejects(w.svc.openBloodlineTx(b.asset, b.wallet), (e: { status?: number }) => e.status === 409, "opened once");
  await writeBloodline(b.asset, 1, 0, "mark-1");
  assert.deepEqual([account(w, b.asset).marks, account(w, b.asset).raw_ticks], [1, RAW_MARK_TICKS[0]]);
  assert.equal(await writeBloodline(b.asset, 1, 0, "mark-1"), await writeBloodline(b.asset, 1, 0, "mark-1"), "one key, one write");
  await assert.rejects(writeBloodline(b.asset, 1, 0, "mark-2"), "the Raw Mark is still being served (RawMark)");
  set(w, b.asset, { raw_ticks: 0 });
  await writeBloodline(b.asset, 1, 0, "mark-2b");
  set(w, b.asset, { raw_ticks: 0 });
  await assert.rejects(writeBloodline(b.asset, 1, 0, "mark-3-nobranch"), "stage 3 needs a branch");
  await writeBloodline(b.asset, 1, 2, "mark-3");
  assert.deepEqual([account(w, b.asset).marks, account(w, b.asset).branch, account(w, b.asset).raw_ticks], [3, 2, RAW_MARK_TICKS[2]]);
  const view = await w.svc.view(b.asset);
  assert.deepEqual(view.blood, { marks: 3, branch: "iron", raw: RAW_MARK_TICKS[2], rawTicks: RAW_MARK_TICKS[2], beastBells: 0 });
  // A pool attempt at band I: the last set stage (2, the third still serving), never raw.
  assert.deepEqual(bloodOf("barbarian", account(w, b.asset), { v2: true, creationSeed: Buffer.alloc(32) }, 1), { marks: 2 });
  // A practice descent's sheet carries the whole mechanic.
  const [sheet] = await beginDescent({ runId: runId(910), rift: 2, practice: true, characters: [b.asset] });
  assert.deepEqual(sheet.blood, { marks: 3, branch: "iron", raw: RAW_MARK_TICKS[2] });
});

test("a Beastfolk: clan and Called from the deal, the pact at level 2 (its type from the bloodline stream), the beast fed every 3 Bells", async () => {
  const w = world(FEATURES);
  const f = await delver(w, "beastfolk", 2);
  await signAndSend(w.fake, (await w.svc.openBloodlineTx(f.asset, f.wallet)).transaction, f.owner);
  const seed = w.fake.read("Character", (await import("../../src/chain/layout.ts")).characterAddress(w.fake.programId, new PublicKey(f.asset)))!.creation_seed as Buffer;
  const dealt = dealtBlood(seed, true);
  assert.deepEqual([account(w, f.asset).clan, account(w, f.asset).called], [dealt.clan, dealt.called ? 1 : 0], "clan and Called copied from the bloodline stream");
  set(w, f.asset, { called: 1 });               // a Called roll, for the pact
  await writeBloodline(f.asset, 2, 0, "pact");
  assert.deepEqual([account(w, f.asset).pact, account(w, f.asset).beast], [dealt.pact, 1], "the pact's type is the third draw");
  await assert.rejects(writeBloodline(f.asset, 2, 0, "pact-again"), "PactTaken");
  await assert.rejects(writeBloodline(f.asset, 3, 0, "feed-early"), "TooSoonToGrow");
  patch(w.fake, f.asset, { bells_entered: 3 });
  await writeBloodline(f.asset, 3, 0, "feed");
  assert.equal(account(w, f.asset).beast, 2);
  const blood = (await w.svc.view(f.asset)).blood as Record<string, unknown>;
  assert.deepEqual([blood.pact, blood.beast, blood.called, blood.beastBells], [["", "summon", "empower", "sense"][dealt.pact], 2, true, 3]);
  assert.equal(bloodOf("beastfolk", account(w, f.asset), { v2: true, creationSeed: seed }, 1)!.beast, 1, "band I caps the beast at stage 1");
});

test("a Dragonkin: the heart set in one transaction with the open, the Words by level; wrong races are refused", async () => {
  const w = world(FEATURES);
  const d = await delver(w, "dragonkin", 3);
  const before = (await w.svc.view(d.asset)).blood;
  assert.deepEqual(before, { heart: "body" }, "a v2 Dragonkin with no account yet: the deal's heart, Body");
  await signAndSend(w.fake, (await w.svc.heartTransaction(d.asset, d.wallet, "mind")).transaction, d.owner);
  assert.equal(account(w, d.asset).heart, 2, "open_bloodline and set_heart in one transaction");
  await writeBloodline(d.asset, 4, 3, "word-burn");
  await assert.rejects(writeBloodline(d.asset, 4, 3, "word-burn-again"), "WordKnown");
  await assert.rejects(writeBloodline(d.asset, 4, 1, "word-stay"), "the second Word needs level 5");
  assert.deepEqual((await w.svc.view(d.asset)).blood, { heart: "mind", words: ["burn"], rawTicks: 0, beastBells: 0 });
  await assert.rejects(writeBloodline(d.asset, 1, 0, "mark-on-dragonkin"), "WrongRace");
  const b = await delver(w, "barbarian");
  await assert.rejects(w.svc.heartTransaction(b.asset, b.wallet, "body"), (e: { status?: number }) => e.status === 400, "only a Dragonkin has a heart set");
  await assert.rejects(w.svc.heartTransaction(d.asset, d.wallet, "soul"), (e: { status?: number }) => e.status === 400);
});

test("a build without bloodlines refuses the routes with 503 and the view has no blood", async () => {
  const w = world({ ...IDL_FEATURES, m3: true });
  const b = await delver(w, "barbarian");
  await assert.rejects(w.svc.openBloodlineTx(b.asset, b.wallet), (e: { status?: number }) => e.status === 503);
  assert.equal((await w.svc.view(b.asset)).blood, undefined);
});
