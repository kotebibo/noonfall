import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { Keypair, PublicKey } from "@solana/web3.js";
import { isProgramError } from "../../src/chain/adapter.ts";
import { FakeChain } from "../../src/chain/fake.ts";
import { createItemCollectionIx, HEIR_EVENTS, recordDescentIx } from "../../src/chain/instructions.ts";
import { IDL_FEATURES, characterAddress, decodeFields, itemAddress, purseAddress, walletRecordAddress, zeroAccount, type Decoded } from "../../src/chain/layout.ts";

const features = { ...IDL_FEATURES, coreAsset: true, m3: true };
const refs = [
  { kind: 1, number: 42, pattern: 3, tier: 2 },
  { kind: 2, number: 9311, pattern: 0, tier: 4 },
  { kind: 3, number: 255, pattern: 0, tier: 0 },
  { kind: 4, number: 65535, pattern: 13, tier: 0 },
  { kind: 5, number: 255, pattern: 0, tier: 0 },
  { kind: 6, number: 10, pattern: 0, tier: 0 },
];
const entry = (item = refs[0], action = 1, name = "A find"): Decoded => ({ action, item, descents: 0, place: 0, name });
const owed = (item: Decoded, place: number): Decoded => ({ action: 6, item, descents: 1, place, name: "An owed find" });
const record = (items: Decoded[], death: Decoded | null = null): Decoded => ({
  descent_id: 1n, input_hash: Buffer.alloc(32), xp_gained: 0, level: 1,
  first_kills: [], essences: [], bell_id: 0, floor: 1, portals: 0, curses: 0, rifts: Buffer.alloc(0), death, items,
});
async function setup() {
  const fake = new FakeChain({ features });
  await fake.send([createItemCollectionIx(fake.programId, fake.authority)]);
  const owner = Keypair.generate().publicKey;
  const asset = Keypair.generate().publicKey;
  const address = characterAddress(fake.programId, asset);
  fake.write("Character", address, { ...zeroAccount("Character"), asset, owner, state: 3, level: 1, descent_id: 1n });
  fake.write("WalletRecord", walletRecordAddress(fake.programId, owner), { ...zeroAccount("WalletRecord"), wallet: owner, living: asset });
  return { fake, owner, asset, address };
}
type Fixture = Awaited<ReturnType<typeof setup>>;
function begin(w: Fixture): void {
  const c = w.fake.read("Character", w.address)!;
  w.fake.write("Character", w.address, { ...c, state: 3, descent_id: 1n });
}
function send(w: Fixture, items: Decoded[], finders: (PublicKey | undefined)[] = [], death: Decoded | null = null) {
  const c = w.fake.read("Character", w.address)!;
  return w.fake.send([recordDescentIx(w.fake.programId, w.fake.authority, w.asset, w.owner, record(items, death), undefined, features, c.descents, finders)]);
}
function events(w: Fixture, name: string): Decoded[] {
  const discriminator = createHash("sha256").update(`event:${name}`).digest().subarray(0, 8);
  return (w.fake.history.at(-1)?.events ?? []).map((e) => Buffer.from(e, "base64"))
    .filter((e) => e.subarray(0, 8).equals(discriminator))
    .map((e) => decodeFields(HEIR_EVENTS[name], e, 8).value);
}
function fund(w: Fixture, amount: bigint): void {
  w.fake.airdrop(purseAddress(w.fake.programId, w.owner), amount);
}

test("two finds mint to the wallet, debit the purse, and emit their identities", async () => {
  const w = await setup();
  fund(w, 30_000_000n);
  await send(w, [entry(refs[0]), entry(refs[1])]);
  for (let i = 0; i < 2; i++) {
    const core = w.fake.coreAsset(itemAddress(w.fake.programId, w.asset, 1, i));
    assert.ok(core?.owner.equals(w.owner));
    assert.equal(core.frozen, false);
  }
  assert.equal(await w.fake.balance(purseAddress(w.fake.programId, w.owner)), 30_000_000n - 2n * 6_406_800n);
  assert.deepEqual(events(w, "ItemMinted").map(({ kind, pattern, tier }) => ({ kind, pattern, tier })), refs.slice(0, 2).map(({ kind, pattern, tier }) => ({ kind, pattern, tier })));
});

test("short purse owes two finds; a later record mints them once", async () => {
  const w = await setup();
  fund(w, 1_000_000n);
  await send(w, [entry(refs[0]), entry(refs[1])]);
  assert.equal(events(w, "ItemOwed").length, 2);
  assert.deepEqual(events(w, "ItemOwed").map(({ kind, pattern, tier }) => ({ kind, pattern, tier })), refs.slice(0, 2).map(({ kind, pattern, tier }) => ({ kind, pattern, tier })));
  assert.equal(w.fake.coreAsset(itemAddress(w.fake.programId, w.asset, 1, 0)), null);
  fund(w, 30_000_000n);
  begin(w);
  await send(w, [owed(refs[0], 0), owed(refs[1], 1)]);
  assert.equal(events(w, "ItemMinted").length, 2);
  for (let i = 0; i < 2; i++) assert.ok(w.fake.coreAsset(itemAddress(w.fake.programId, w.asset, 1, i))?.owner.equals(w.owner));
  begin(w);
  const before = w.fake.exportState();
  await assert.rejects(send(w, [owed(refs[0], 0)]), (err) => isProgramError(err, "AlreadyMinted"));
  assert.deepEqual(w.fake.exportState(), before);
});

test("an owed mint without funds stays owed without a new event; explicit owe emits", async () => {
  const w = await setup();
  await send(w, [entry(refs[0], 2, "")]);
  assert.equal(events(w, "ItemOwed").length, 1);
  begin(w);
  await send(w, [owed(refs[0], 0)]);
  assert.equal(events(w, "ItemOwed").length, 0);
  assert.equal(events(w, "ItemMinted").length, 0);
});

test("owed mint rejects an unrecorded descent and a different owner's finder", async () => {
  const w = await setup();
  await assert.rejects(send(w, [owed(refs[0], 0)]), (err) => isProgramError(err, "NotRecorded"));
  const other = Keypair.generate().publicKey;
  const finder = Keypair.generate().publicKey;
  w.fake.write("Character", characterAddress(w.fake.programId, finder), { ...zeroAccount("Character"), asset: finder, owner: other, descents: 1 });
  await assert.rejects(send(w, [owed(refs[0], 0)], [finder]), (err) => isProgramError(err, "NotOwner"));
});

test("each C16 kind mints", async () => {
  const w = await setup();
  fund(w, 100_000_000n);
  await send(w, refs.map((ref) => entry(ref)));
  assert.equal(events(w, "ItemMinted").length, 6);
  for (let i = 0; i < refs.length; i++) assert.ok(w.fake.coreAsset(itemAddress(w.fake.programId, w.asset, 1, i))?.owner.equals(w.owner));
});

test("invalid identity fields, names, item count and death are refused", async (t) => {
  const cases: [string, Decoded][] = [
    ["kind zero", entry({ ...refs[0], kind: 0 })], ["kind seven", entry({ ...refs[0], kind: 7 })],
    ["equipment number", entry({ ...refs[0], number: 0 })], ["equipment number high", entry({ ...refs[0], number: 4096 })],
    ["equipment pattern", entry({ ...refs[0], pattern: 0 })], ["equipment pattern high", entry({ ...refs[0], pattern: 16 })],
    ["equipment tier", entry({ ...refs[0], tier: 1 })], ["equipment tier high", entry({ ...refs[0], tier: 6 })],
    ["relic number", entry({ ...refs[1], number: 0 })], ["relic number high", entry({ ...refs[1], number: 10000 })],
    ["relic pattern", entry({ ...refs[1], pattern: 1 })], ["relic tier", entry({ ...refs[1], tier: 3 })],
    ["rift number", entry({ ...refs[2], number: 0 })], ["rift number high", entry({ ...refs[2], number: 256 })],
    ["rift pattern", entry({ ...refs[2], pattern: 1 })], ["rift tier", entry({ ...refs[2], tier: 1 })],
    ["phial number", entry({ ...refs[3], number: 0 })], ["phial pattern", entry({ ...refs[3], pattern: 0 })],
    ["phial pattern high", entry({ ...refs[3], pattern: 14 })], ["phial tier", entry({ ...refs[3], tier: 1 })],
    ["regalia number", entry({ ...refs[4], number: 0 })], ["regalia number high", entry({ ...refs[4], number: 256 })],
    ["regalia pattern", entry({ ...refs[4], pattern: 1 })], ["regalia tier", entry({ ...refs[4], tier: 1 })],
    ["lordstone number", entry({ ...refs[5], number: 0 })], ["lordstone number high", entry({ ...refs[5], number: 11 })],
    ["lordstone pattern", entry({ ...refs[5], pattern: 1 })], ["lordstone tier", entry({ ...refs[5], tier: 1 })],
    ["empty name", entry(refs[0], 1, "")], ["long UTF-8 name", entry(refs[0], 1, "é".repeat(17))],
    ["control character", entry(refs[0], 1, "bad\nname")],
  ];
  const w = await setup();
  for (const [label, item] of cases) await t.test(label, async () => {
    await assert.rejects(send(w, [item]), (err) => isProgramError(err, "InvalidItem"));
  });
  await t.test("ninth item", async () => {
    await assert.rejects(send(w, Array.from({ length: 9 }, () => entry())), (err) => isProgramError(err, "InvalidItem"));
  });
  await t.test("find on death", async () => {
    await assert.rejects(send(w, [entry()], [], { tick: 1, cause: 1 }), (err) => isProgramError(err, "InvalidItem"));
  });
});

test("carried actions without a lock are refused", async () => {
  const w = await setup();
  for (const action of [3, 4, 5]) {
    const ix = recordDescentIx(w.fake.programId, w.fake.authority, w.asset, w.owner, record([entry(refs[0], action)]), undefined, features, 0, [], [Keypair.generate().publicKey]);
    await assert.rejects(w.fake.send([ix]), (err) => isProgramError(err, "CarriedMismatch"));
  }
});

test("a later descent of another character of the same wallet can mint an owed find", async () => {
  const w = await setup();
  const finder = Keypair.generate().publicKey;
  w.fake.write("Character", characterAddress(w.fake.programId, finder), {
    ...zeroAccount("Character"), asset: finder, owner: w.owner, descents: 1,
  });
  fund(w, 10_000_000n);
  await send(w, [owed(refs[0], 0)], [finder]);
  const address = itemAddress(w.fake.programId, finder, 1, 0);
  assert.ok(w.fake.coreAsset(address)?.owner.equals(w.owner));
  assert.ok(events(w, "ItemMinted")[0].character.equals(finder));
});

test("the purse threshold is checked again after each mint", async () => {
  const w = await setup();
  fund(w, 7_736_160n);
  await send(w, [entry(refs[0]), entry(refs[1])]);
  assert.equal(events(w, "ItemMinted").length, 1);
  assert.equal(events(w, "ItemOwed").length, 1);
  assert.equal(await w.fake.balance(purseAddress(w.fake.programId, w.owner)), 1_329_360n);
});
