import { test } from "node:test";
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { Keypair, PublicKey, Transaction, type TransactionInstruction } from "@solana/web3.js";
import { isProgramError } from "../../src/chain/adapter.ts";
import { condemnCharacterIx, cureCursesIx, deleteEssenceIx, HEIR_EVENTS, instructionsFor, recordTitheIx } from "../../src/chain/instructions.ts";
import { characterAddress, decodeFields, IDL_FEATURES, walletRecordAddress } from "../../src/chain/layout.ts";
import { characterView, decodeCharacter } from "../../src/chain/sheet.ts";
import { character, funded, levelTwo, patch, world, type World } from "./helpers.ts";

async function send(w: World, ix: TransactionInstruction, signers: Keypair[] = [w.fake.authorityKeypair]): Promise<string> {
  const tx = new Transaction({ feePayer: signers[0].publicKey, recentBlockhash: await w.fake.recentBlockhash() }).add(ix);
  tx.sign(...signers);
  return w.fake.sendRaw(tx.serialize());
}

function event(w: World, name: string): Record<string, any> {
  const encoded = w.fake.history.at(-1)?.events?.[0];
  assert.ok(encoded);
  const bytes = Buffer.from(encoded, "base64");
  assert.deepEqual(bytes.subarray(0, 8), createHash("sha256").update(`event:${name}`).digest().subarray(0, 8));
  const decoded = decodeFields(HEIR_EVENTS[name], bytes, 8);
  assert.equal(decoded.end, bytes.length);
  return decoded.value;
}

async function refused(promise: Promise<unknown>, name: string): Promise<void> {
  await assert.rejects(promise, (err: unknown) => isProgramError(err, name), name);
}

test("temple instructions are only declared on M3 builds", () => {
  for (const name of ["delete_essence", "cure_curses", "record_tithe", "condemn_character"]) {
    assert.ok(instructionsFor({ ...IDL_FEATURES, m3: true })[name]);
    assert.equal(instructionsFor({ ...IDL_FEATURES, m3: false })[name], undefined);
  }
});

test("delete essence checks authority, life and slot, then clears the slot and emits", async () => {
  const w = world({ ...IDL_FEATURES, m3: true });
  const owner = funded(w.fake);
  const assetText = await character(w, owner);
  const asset = new PublicKey(assetText);
  const ix = (slot: number, authority = w.fake.authority) => deleteEssenceIx(w.fake.programId, authority, asset, slot);
  const stranger = funded(w.fake);
  await refused(send(w, ix(0, stranger.publicKey), [stranger]), "Unauthorized");
  await refused(send(w, ix(0)), "SlotEmpty");
  await refused(send(w, ix(255)), "SlotEmpty");
  levelTwo(w.fake, assetText);
  patch(w.fake, assetText, { state: 3 });
  await refused(send(w, ix(0)), "InDescent");
  patch(w.fake, assetText, { state: 4 });
  await refused(send(w, ix(0)), "NotAlive");
  patch(w.fake, assetText, { state: 2 });
  await send(w, ix(0));
  const account = await w.svc.mustAccount(asset);
  assert.deepEqual(account.essences[0], { id: 0, grade: 0, rated: 0, colour: 0 });
  assert.equal(account.deletions, 1);
  assert.deepEqual(event(w, "EssenceDeleted"), { asset, slot: 0, id: 1, deletions: 1 });
});

test("cure curses checks authority, life and stack bounds, including fading below fifteen", async () => {
  const w = world({ ...IDL_FEATURES, m3: true });
  const owner = funded(w.fake);
  const assetText = await character(w, owner);
  const asset = new PublicKey(assetText);
  const ix = (stacks: number, authority = w.fake.authority) => cureCursesIx(w.fake.programId, authority, asset, stacks);
  const stranger = funded(w.fake);
  await refused(send(w, ix(1, stranger.publicKey), [stranger]), "Unauthorized");
  patch(w.fake, assetText, { curse_stacks: 30, state: 3 });
  await refused(send(w, ix(1)), "InDescent");
  patch(w.fake, assetText, { state: 4 });
  await refused(send(w, ix(1)), "NotAlive");
  patch(w.fake, assetText, { state: 2 });
  await refused(send(w, ix(0)), "InvalidCurses");
  await refused(send(w, ix(31)), "InvalidCurses");
  await send(w, ix(15));
  assert.equal((await w.svc.mustAccount(asset)).curse_stacks, 15);
  assert.deepEqual(event(w, "CursesCured"), { asset, stacks: 15, left: 15 });
  await send(w, ix(1));
  assert.equal((await w.svc.mustAccount(asset)).curse_stacks, 0);
  assert.deepEqual(event(w, "CursesCured"), { asset, stacks: 1, left: 0 });
});

test("Tithe order, due dates, deferral limit and condemnation follow the C6 rules", async () => {
  const w = world({ ...IDL_FEATURES, m3: true });
  const owner = funded(w.fake);
  const assetText = await character(w, owner);
  const asset = new PublicKey(assetText);
  const ix = (year: number, deferred = false, authority = w.fake.authority) => recordTitheIx(w.fake.programId, authority, asset, year, 123, deferred);
  const condemn = (cause: number, ownerSigner?: PublicKey, authority = w.fake.authority) => condemnCharacterIx(w.fake.programId, authority, asset, owner.publicKey, cause, ownerSigner);
  const stranger = funded(w.fake);
  await refused(send(w, ix(1, false, stranger.publicKey), [stranger]), "Unauthorized");
  await refused(send(w, condemn(1, undefined, stranger.publicKey), [stranger]), "Unauthorized");
  patch(w.fake, assetText, { state: 4 });
  await refused(send(w, ix(1)), "NotAlive");
  await refused(send(w, condemn(1)), "NotAlive");
  patch(w.fake, assetText, { state: 3, race: 4, bells_entered: 11 });
  await refused(send(w, condemn(1)), "InDescent");
  await refused(send(w, ix(2)), "TitheOutOfOrder");
  await refused(send(w, ix(1)), "TitheNotDue");
  patch(w.fake, assetText, { bells_entered: 12, race: 1 });
  await refused(send(w, ix(1, true)), "NoDeferral");
  patch(w.fake, assetText, { race: 4, tithe_flags: 0x80 });
  await send(w, ix(1, true));
  assert.deepEqual(event(w, "TitheRecorded"), { asset, year: 1, amount: 123, deferred: true });
  let account = await w.svc.mustAccount(asset);
  assert.equal(account.tithe_year, 1);
  assert.equal(account.tithe_flags, 0x81);
  assert.equal(account.tithe_deferrals, 1);
  await refused(send(w, ix(1)), "TitheOutOfOrder");
  patch(w.fake, assetText, { state: 2, bells_entered: 24 });
  await send(w, ix(2));
  patch(w.fake, assetText, { bells_entered: 36 });
  await send(w, ix(3));
  account = await w.svc.mustAccount(asset);
  assert.equal(account.tithe_year, 3);
  assert.equal(account.tithe_flags, 0x80);
  assert.equal(account.tithe_deferrals, 1);
  await refused(send(w, condemn(0)), "InvalidCause");
  await refused(send(w, condemn(1)), "TitheNotOverdue");
  patch(w.fake, assetText, { bells_entered: 50 });
  const deathSlot = w.fake.slot;
  await send(w, condemn(1));
  account = await w.svc.mustAccount(asset);
  assert.equal(account.state, 4);
  assert.equal(account.died_slot, BigInt(deathSlot));
  assert.equal(account.death_cause, 65281);
  assert.equal(account.death_tick, 0);
  assert.deepEqual(account.death_input_hash, Buffer.alloc(32));
  const wallet = w.fake.read("WalletRecord", walletRecordAddress(w.fake.programId, owner.publicKey))!;
  assert.ok(wallet.living.equals(PublicKey.default));
  assert.equal(wallet.deaths, 1);
  assert.deepEqual(event(w, "CharacterDied"), { asset, slot: BigInt(deathSlot), input_hash: Buffer.alloc(32), tick: 0, cause: 65281, level: account.level });
});

test("surrender needs the correct owner signature and writes a surrender death", async () => {
  const w = world({ ...IDL_FEATURES, m3: true });
  const owner = funded(w.fake);
  const assetText = await character(w, owner);
  const asset = new PublicKey(assetText);
  const stranger = funded(w.fake);
  const ix = (signer?: PublicKey) => condemnCharacterIx(w.fake.programId, w.fake.authority, asset, owner.publicKey, 2, signer);
  await refused(send(w, ix()), "NotOwner");
  await refused(send(w, ix(stranger.publicKey), [w.fake.authorityKeypair, stranger]), "NotOwner");
  await send(w, ix(owner.publicKey), [w.fake.authorityKeypair, owner]);
  const account = await w.svc.mustAccount(asset);
  assert.equal(account.state, 4);
  assert.equal(account.death_cause, 65282);
  assert.equal(event(w, "CharacterDied").cause, 65282);
  const wallet = w.fake.read("WalletRecord", walletRecordAddress(w.fake.programId, owner.publicKey))!;
  assert.ok(wallet.living.equals(PublicKey.default));
  assert.equal(wallet.deaths, 1);
});

test("race deferral allowances are enforced at their boundary", async () => {
  for (const [race, limit] of [[1, 0], [2, 0], [3, 0], [4, 2], [5, 3], [6, 0]]) {
    const w = world({ ...IDL_FEATURES, m3: true });
    const owner = funded(w.fake);
    const assetText = await character(w, owner);
    const asset = new PublicKey(assetText);
    patch(w.fake, assetText, { race, bells_entered: 48 });
    for (let year = 1; year <= limit; year++) {
      await send(w, recordTitheIx(w.fake.programId, w.fake.authority, asset, year, 0, true));
    }
    await refused(send(w, recordTitheIx(w.fake.programId, w.fake.authority, asset, limit + 1, 0, true)), "NoDeferral");
    assert.equal((await w.svc.mustAccount(asset)).tithe_deferrals, limit);
  }
});

test("the M3 character view reads temple fields at their C10 offsets", async () => {
  const w = world({ ...IDL_FEATURES, m3: true });
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  const data = await w.fake.getAccount(characterAddress(w.fake.programId, new PublicKey(asset)));
  assert.ok(data);
  data[443] = 23;
  data[576] = 4;
  data.writeUInt16LE(513, 577);
  data[579] = 3;
  data[580] = 2;
  const account = decodeCharacter(data);
  const view = characterView(account, undefined, true);
  assert.deepEqual(
    [view.curses, view.deletions, view.titheYear, view.titheDeferred, view.titheDeferrals],
    [23, 4, 513, true, 2],
  );
  const older = characterView(account, undefined, false);
  assert.deepEqual(
    [older.curses, older.deletions, older.titheYear, older.titheDeferred, older.titheDeferrals],
    [23, 0, 0, false, 0], // C10 M2 already exposes curses; the Tithe fields remain M3-only.
  );
});
