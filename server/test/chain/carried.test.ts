import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { Keypair, Transaction, type PublicKey, type TransactionInstruction } from "@solana/web3.js";
import { FakeChain } from "../../src/chain/fake.ts";
import { isProgramError } from "../../src/chain/adapter.ts";
import { abandonDescentIx, beginDescentIx, burnItemIx, createItemCollectionIx, recordDescentIx, releaseItemIx } from "../../src/chain/instructions.ts";
import { characterAddress, configAddress, IDL_FEATURES, itemAddress, memberAddress, purseAddress, walletRecordAddress, zeroAccount, type Decoded } from "../../src/chain/layout.ts";

const features = { ...IDL_FEATURES, m3: true, coreAsset: true };
const entry = (action: number): Decoded => ({ action, item: action === 1 ? { kind: 1, number: 42, pattern: 3, tier: 2 } : { kind: 0, number: 0, pattern: 0, tier: 0 }, descents: 0, place: 0, name: action === 1 ? "Find" : "" });
const record = (items: Decoded[]): Decoded => ({ descent_id: 1n, input_hash: Buffer.alloc(32), xp_gained: 0, level: 1, first_kills: [], essences: [], bell_id: 0, floor: 1, portals: 0, curses: 0, rifts: Buffer.alloc(0), death: null, items });

async function setup(refs: Decoded[] = Array.from({ length: 3 }, () => ({ kind: 1, number: 42, pattern: 3, tier: 2 }))) {
  const fake = new FakeChain({ features });
  const ownerKeypair = Keypair.generate();
  const owner = ownerKeypair.publicKey;
  const asset = Keypair.generate().publicKey;
  const character = characterAddress(fake.programId, asset);
  fake.write("Character", character, { ...zeroAccount("Character"), asset, owner, state: 3, level: 1, descent_id: 1n });
  fake.write("WalletRecord", walletRecordAddress(fake.programId, owner), { ...zeroAccount("WalletRecord"), wallet: owner, living: asset });
  fake.airdrop(purseAddress(fake.programId, owner), 100_000_000n);
  await fake.send([createItemCollectionIx(fake.programId, fake.authority)]);
  await fake.send([recordDescentIx(fake.programId, fake.authority, asset, owner, record(refs.map((item) => ({ ...entry(1), item }))), undefined, features)]);
  const items = refs.map((_, i) => itemAddress(fake.programId, asset, 1, i));
  return { fake, owner, ownerKeypair, asset, character, items };
}

test("carried assets freeze, settle and release", async () => {
  const w = await setup();
  await w.fake.send([beginDescentIx(w.fake.programId, w.fake.authority, w.asset, 1n, undefined, features, w.items)]);
  const state = w.fake.read("Character", w.character)!;
  assert.equal(state.carried, 3);
  assert.deepEqual(state.carried_hash, createHash("sha256").update(Buffer.concat(w.items.map((a) => a.toBuffer()))).digest().subarray(0, 16));
  assert.ok(w.items.every((a) => w.fake.coreAsset(a)?.frozen));
  const settle = (items: typeof w.items, actions: number[]) => w.fake.send([recordDescentIx(w.fake.programId, w.fake.authority, w.asset, w.owner, record(actions.map(entry)), undefined, features, 1, [], items)]);
  await assert.rejects(settle([...w.items].reverse(), [3, 4, 5]), (e) => isProgramError(e, "CarriedMismatch"));
  await assert.rejects(w.fake.send([abandonDescentIx(w.fake.programId, w.fake.authority, w.asset, features, w.items.slice(1))]), (e) => isProgramError(e, "CarriedMismatch"));
  await settle(w.items, [3, 4, 5]);
  assert.equal(w.fake.coreAsset(w.items[0])?.frozen, false);
  assert.ok(w.fake.coreAsset(w.items[1])?.owner.equals(configAddress(w.fake.programId)));
  assert.equal(w.fake.coreAsset(w.items[2]), null);
  assert.equal(w.fake.read("Character", w.character)!.carried, 0);
  await w.fake.send([releaseItemIx(w.fake.programId, w.fake.authority, w.items[1], w.owner)]);
  assert.equal(w.fake.coreAsset(w.items[1])?.frozen, false);
});

type World = Awaited<ReturnType<typeof setup>>;
const equipment = { kind: 1, number: 42, pattern: 3, tier: 2 };
const relic = (number: number) => ({ kind: 2, number, pattern: 0, tier: String(number).length });
const programError = (name: string) => (error: unknown) => isProgramError(error, name);

function begin(w: World, items: PublicKey[] = w.items, attempt?: { pool: PublicKey; party: PublicKey; membership: PublicKey }) {
  return w.fake.send([beginDescentIx(w.fake.programId, w.fake.authority, w.asset, 1n, attempt, features, items)]);
}

function settle(w: World, actions: number[], items: PublicKey[] = w.items) {
  return w.fake.send([recordDescentIx(w.fake.programId, w.fake.authority, w.asset, w.owner,
    record(actions.map(entry)), undefined, features, 1, [], items)]);
}

async function signed(w: World, ix: TransactionInstruction, signer: Keypair): Promise<string> {
  const tx = new Transaction({ feePayer: w.fake.authority, recentBlockhash: await w.fake.recentBlockhash() });
  tx.add(ix);
  tx.partialSign(w.fake.authorityKeypair, signer);
  return w.fake.sendRaw(tx.serialize());
}

function attempt(w: World, band: number) {
  const pool = Keypair.generate().publicKey;
  const party = Keypair.generate().publicKey;
  const membership = memberAddress(w.fake.programId, pool, w.owner);
  const c = w.fake.read("Character", w.character)!;
  w.fake.write("RiftPool", pool, { ...zeroAccount("RiftPool"), band });
  const partyState = zeroAccount("PartyEntry");
  const characters = [...partyState.characters];
  characters[0] = w.asset;
  w.fake.write("PartyEntry", party, { ...partyState, pool, member_count: 1, characters });
  w.fake.write("Membership", membership, { ...zeroAccount("Membership"), party, character: w.asset,
    index: 0, descents_at_entry: c.descents });
  return { pool, party, membership };
}

test("begin rejects too many assets, a foreign owner, non-items and frozen items", async () => {
  const w = await setup();
  await assert.rejects(begin(w, Array.from({ length: 9 }, () => w.items[0])), programError("InvalidItem"));
  const otherAsset = Keypair.generate().publicKey;
  const otherOwner = Keypair.generate().publicKey;
  const otherCharacter = characterAddress(w.fake.programId, otherAsset);
  w.fake.write("Character", otherCharacter, { ...zeroAccount("Character"), asset: otherAsset, owner: otherOwner, state: 2, level: 1 });
  await assert.rejects(w.fake.send([beginDescentIx(w.fake.programId, w.fake.authority, otherAsset, 1n, undefined, features, [w.items[0]])]), programError("NotOwner"));
  await assert.rejects(begin(w, [Keypair.generate().publicKey]), programError("NotAnItem"));
  await begin(w, [w.items[0]]);
  w.fake.write("Character", w.character, { ...w.fake.read("Character", w.character)!, state: 2 });
  await assert.rejects(begin(w, [w.items[0]]), programError("ItemHeld"));
});

test("pool band limits equipment tier, relic quantity and best relic tier", async (t) => {
  await t.test("equipment above band", async () => {
    const w = await setup([equipment]);
    await assert.rejects(begin(w, w.items, attempt(w, 1)), programError("ItemAboveBand"));
  });
  await t.test("too many relics", async () => {
    const w = await setup([relic(1234), relic(5678)]);
    await assert.rejects(begin(w, w.items, attempt(w, 1)), programError("RelicsAboveBand"));
  });
  await t.test("relic better than band permits", async () => {
    const w = await setup([relic(123)]);
    await assert.rejects(begin(w, w.items, attempt(w, 1)), programError("RelicsAboveBand"));
  });
});

test("abandon checks order and count, thaws everything and clears the commitment", async () => {
  const w = await setup();
  await begin(w);
  const abandon = (items: PublicKey[]) => w.fake.send([abandonDescentIx(w.fake.programId, w.fake.authority, w.asset, features, items)]);
  await assert.rejects(abandon([...w.items].reverse()), programError("CarriedMismatch"));
  await assert.rejects(abandon(w.items.slice(0, 2)), programError("CarriedMismatch"));
  await abandon(w.items);
  assert.ok(w.items.every((address) => w.fake.coreAsset(address)?.frozen === false));
  const c = w.fake.read("Character", w.character)!;
  assert.equal(c.carried, 0);
  assert.deepEqual(c.carried_hash, Buffer.alloc(16));
});

test("release requires the authority and Guild custody", async () => {
  const w = await setup();
  await assert.rejects(w.fake.send([releaseItemIx(w.fake.programId, w.fake.authority, w.items[0], w.owner)]), programError("NotInCustody"));
  await begin(w, [w.items[0]]);
  await settle(w, [4], [w.items[0]]);
  const stranger = Keypair.generate();
  const ix = releaseItemIx(w.fake.programId, stranger.publicKey, w.items[0], w.owner);
  await assert.rejects(signed(w, ix, stranger), programError("Unauthorized"));
});

test("salvage and sale require the owning signer and an unfrozen item", async (t) => {
  for (const why of [1, 3]) {
    await t.test(`reason ${why}`, async () => {
      const w = await setup();
      const purse = purseAddress(w.fake.programId, w.owner);
      const stranger = Keypair.generate();
      const wrong = burnItemIx(w.fake.programId, w.fake.authority, w.items[0], purse, why, stranger.publicKey);
      await assert.rejects(signed(w, wrong, stranger), programError("NotOwner"));
      await begin(w, [w.items[0]]);
      const held = burnItemIx(w.fake.programId, w.fake.authority, w.items[0], purse, why, w.owner);
      await assert.rejects(signed(w, held, w.ownerKeypair), programError("ItemHeld"));
      await w.fake.send([abandonDescentIx(w.fake.programId, w.fake.authority, w.asset, features, [w.items[0]])]);
      const before = await w.fake.balance(purse);
      await signed(w, held, w.ownerKeypair);
      assert.equal(w.fake.coreAsset(w.items[0]), null);
      assert.equal(await w.fake.balance(purse) - before, 4_906_800n);
    });
  }
});

test("forfeit burns only an asset in Guild custody and pays its rent to the named purse", async () => {
  const w = await setup();
  const purse = purseAddress(w.fake.programId, w.owner);
  const ix = burnItemIx(w.fake.programId, w.fake.authority, w.items[0], purse, 2);
  await assert.rejects(w.fake.send([ix]), programError("NotInCustody"));
  await begin(w, [w.items[0]]);
  await settle(w, [4], [w.items[0]]);
  const before = await w.fake.balance(purse);
  await w.fake.send([ix]);
  assert.equal(w.fake.coreAsset(w.items[0]), null);
  assert.equal(await w.fake.balance(purse) - before, 4_906_800n);
});

test("a record cannot omit or add carried entries", async () => {
  const w = await setup();
  await begin(w, w.items.slice(0, 2));
  await assert.rejects(settle(w, [], []), programError("CarriedMismatch"));
  await assert.rejects(settle(w, [3], w.items.slice(0, 1)), programError("CarriedMismatch"));
  await assert.rejects(settle(w, [3, 3, 3], w.items), programError("CarriedMismatch"));
});

test("begin accepts each carried count from one through eight", async (t) => {
  for (let count = 1; count <= 8; count++) {
    await t.test(`${count} assets`, async () => {
      const w = await setup(Array.from({ length: count }, () => equipment));
      await begin(w);
      assert.equal(w.fake.read("Character", w.character)!.carried, count);
      assert.ok(w.items.every((address) => w.fake.coreAsset(address)?.frozen));
    });
  }
});
