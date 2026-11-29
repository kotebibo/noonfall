import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { Keypair, PublicKey, Transaction, type TransactionInstruction } from "@solana/web3.js";
import { isProgramError } from "../../src/chain/adapter.ts";
import { FakeChain } from "../../src/chain/fake.ts";
import { beginDescentIx, createItemCollectionIx, delistIx, HEIR_EVENTS, listItemIx, recordDescentIx, settleSaleIx } from "../../src/chain/instructions.ts";
import { accountDiscriminator, characterAddress, decodeAccount, encodeFields, IDL_FEATURES, itemAddress, listingAddress, purseAddress, walletRecordAddress, zeroAccount } from "../../src/chain/layout.ts";

const features = { ...IDL_FEATURES, m3: true, coreAsset: true };

async function setup() {
  const fake = new FakeChain({ features, now: 123456 });
  const owner = Keypair.generate();
  const characterAsset = Keypair.generate().publicKey;
  const character = characterAddress(fake.programId, characterAsset);
  fake.airdrop(owner.publicKey, 100_000_000n);
  fake.write("Character", character, { ...zeroAccount("Character"), asset: characterAsset, owner: owner.publicKey, state: 3, level: 1, descent_id: 1n });
  fake.write("WalletRecord", walletRecordAddress(fake.programId, owner.publicKey), { ...zeroAccount("WalletRecord"), wallet: owner.publicKey, living: characterAsset });
  fake.airdrop(purseAddress(fake.programId, owner.publicKey), 100_000_000n);
  await fake.send([createItemCollectionIx(fake.programId, fake.authority)]);
  const record = { descent_id: 1n, input_hash: Buffer.alloc(32), xp_gained: 0, level: 1, first_kills: [], essences: [], bell_id: 0, floor: 1, portals: 0, curses: 0, rifts: Buffer.alloc(0), death: null,
    items: [{ action: 1, item: { kind: 1, number: 42, pattern: 3, tier: 2 }, descents: 0, place: 0, name: "Find" }] };
  await fake.send([recordDescentIx(fake.programId, fake.authority, characterAsset, owner.publicKey, record, undefined, features)]);
  const asset = itemAddress(fake.programId, characterAsset, 1, 0);
  return { fake, owner, characterAsset, character, asset, listing: listingAddress(fake.programId, asset) };
}

type World = Awaited<ReturnType<typeof setup>>;
async function signed(w: World, ix: TransactionInstruction, signer: Keypair) {
  const tx = new Transaction({ feePayer: w.fake.authority, recentBlockhash: await w.fake.recentBlockhash() }).add(ix);
  tx.partialSign(w.fake.authorityKeypair, signer);
  return w.fake.sendRaw(tx.serialize());
}
function list(w: World, owner = w.owner.publicKey, asset = w.asset, character = w.characterAsset) {
  return listItemIx(w.fake.programId, owner, w.fake.authority, character, asset, 123n, 456n);
}
function event(w: World, name: string, fields: Record<string, unknown>) {
  const discriminator = createHash("sha256").update(`event:${name}`).digest().subarray(0, 8);
  assert.equal(w.fake.history.at(-1)?.events?.[0], Buffer.concat([discriminator, encodeFields(HEIR_EVENTS[name], fields)]).toString("base64"));
}
const error = (name: string) => (e: unknown) => isProgramError(e, name);

test("list_item writes the 130-byte listing, freezes the item and emits its event", async () => {
  const w = await setup();
  const before = await w.fake.balance(w.owner.publicKey);
  await signed(w, list(w), w.owner);
  const bytes = (await w.fake.getAccount(w.listing))!;
  assert.equal(bytes.length, 130);
  assert.deepEqual(bytes.subarray(0, 8), accountDiscriminator("Listing"));
  assert.equal(bytes[8], 1);
  assert.deepEqual(bytes.subarray(9, 41), w.asset.toBuffer());
  assert.deepEqual(bytes.subarray(41, 73), w.owner.publicKey.toBuffer());
  assert.deepEqual(bytes.subarray(73, 105), w.characterAsset.toBuffer());
  assert.equal(bytes.readBigUInt64LE(105), 123n);
  assert.equal(bytes.readBigUInt64LE(113), 456n);
  assert.equal(bytes.readBigInt64LE(121), 123456n);
  assert.equal(bytes[129], PublicKey.findProgramAddressSync([Buffer.from("listing"), w.asset.toBuffer()], w.fake.programId)[1]);
  assert.equal(decodeAccount("Listing", bytes).price, 123n);
  assert.equal(before - await w.fake.balance(w.owner.publicKey), 258n * 6960n);
  assert.equal(w.fake.coreAsset(w.asset)?.frozen, true);
  event(w, "ItemListed", { asset: w.asset, seller: w.owner.publicKey, character: w.characterAsset, price: 123n, listing_id: 456n });
  await assert.rejects(signed(w, list(w), w.owner));
});

test("list_item refuses wrong owners, unavailable characters and invalid or held assets", async (t) => {
  for (const scenario of ["asset owner", "character owner", "dead", "descent", "non-item", "held"] as const) {
    await t.test(scenario, async () => {
      const w = await setup();
      const stranger = Keypair.generate();
      let ix = list(w);
      let signer = w.owner;
      let expected = "NotOwner";
      if (scenario === "asset owner") {
        w.fake.write("Character", w.character, { ...w.fake.read("Character", w.character)!, owner: stranger.publicKey });
        w.fake.airdrop(stranger.publicKey, 100_000_000n);
        ix = list(w, stranger.publicKey); signer = stranger;
      } else if (scenario === "character owner") {
        w.fake.write("Character", w.character, { ...w.fake.read("Character", w.character)!, owner: stranger.publicKey });
      } else if (scenario === "dead" || scenario === "descent") {
        w.fake.write("Character", w.character, { ...w.fake.read("Character", w.character)!, state: scenario === "dead" ? 4 : 3 });
        expected = scenario === "dead" ? "NotAlive" : "InDescent";
      } else if (scenario === "non-item") {
        ix = list(w, w.owner.publicKey, Keypair.generate().publicKey); expected = "NotAnItem";
      } else {
        await w.fake.send([beginDescentIx(w.fake.programId, w.fake.authority, w.characterAsset, 2n, undefined, features, [w.asset])]);
        w.fake.write("Character", w.character, { ...w.fake.read("Character", w.character)!, state: 2 });
        expected = "ItemHeld";
      }
      await assert.rejects(signed(w, ix, signer), error(expected));
    });
  }
});

test("settle_sale transfers and thaws the item, closes and refunds the listing, and emits", async () => {
  const w = await setup(); const buyer = Keypair.generate().publicKey;
  await signed(w, list(w), w.owner);
  const balance = await w.fake.balance(w.owner.publicKey);
  const stranger = Keypair.generate();
  await assert.rejects(signed(w, settleSaleIx(w.fake.programId, stranger.publicKey, w.asset, buyer, w.owner.publicKey), stranger), error("Unauthorized"));
  await w.fake.send([settleSaleIx(w.fake.programId, w.fake.authority, w.asset, buyer, w.owner.publicKey)]);
  assert.ok(w.fake.coreAsset(w.asset)?.owner.equals(buyer));
  assert.equal(w.fake.coreAsset(w.asset)?.frozen, false);
  assert.equal(await w.fake.getAccount(w.listing), null);
  assert.equal(await w.fake.balance(w.owner.publicKey) - balance, 258n * 6960n);
  event(w, "ItemSold", { asset: w.asset, seller: w.owner.publicKey, buyer, price: 123n, listing_id: 456n });
});

test("delist accepts the seller or authority and refuses others", async (t) => {
  for (const who of ["seller", "authority"] as const) await t.test(who, async () => {
    const w = await setup(); await signed(w, list(w), w.owner);
    const stranger = Keypair.generate();
    await assert.rejects(signed(w, delistIx(w.fake.programId, stranger.publicKey, w.asset, w.owner.publicKey), stranger), error("Unauthorized"));
    const before = await w.fake.balance(w.owner.publicKey);
    const signer = who === "seller" ? w.owner.publicKey : w.fake.authority;
    const ix = delistIx(w.fake.programId, signer, w.asset, w.owner.publicKey);
    if (who === "seller") await signed(w, ix, w.owner); else await w.fake.send([ix]);
    assert.equal(w.fake.coreAsset(w.asset)?.frozen, false);
    assert.ok(w.fake.coreAsset(w.asset)?.owner.equals(w.owner.publicKey));
    assert.equal(await w.fake.getAccount(w.listing), null);
    assert.equal(await w.fake.balance(w.owner.publicKey) - before, 258n * 6960n);
    event(w, "ItemDelisted", { asset: w.asset, by: signer });
  });
});
