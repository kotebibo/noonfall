// The wallet rail and the season's Bell reaping on the fake (P7, T-173): a SOL and a USDC listing
// sell through buy_item signed by the buyer alone, the listing closes and the asset is railBought
// in the registry; shard listings keep C17's settle_sale; the reaping job closes only revealed
// Bells at least BELL_REAP_BELLS old, and a rerun closes nothing.
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { Keypair, PublicKey, Transaction } from "@solana/web3.js";
import { isProgramError } from "../../src/chain/adapter.ts";
import { reapBells, BellService } from "../../src/chain/bells.ts";
import { FakeChain } from "../../src/chain/fake.ts";
import { commitBellIx, createItemCollectionIx, listItemIx, recordDescentIx, revealBellIx, settleSaleIx } from "../../src/chain/instructions.ts";
import { MarketService } from "../../src/chain/market.ts";
import { CharacterService } from "../../src/chain/characters.ts";
import {
  BELL_REAP_BELLS, BELL_SECONDS, IDL_FEATURES, MIN_PRICE_LAMPORTS, RAIL, USDC_CENT, bellAddress, characterAddress, configAddress, decodeAccount,
  itemAddress, listingAddress, purseAddress, walletFee, walletRecordAddress, zeroAccount,
} from "../../src/chain/layout.ts";

const features = { ...IDL_FEATURES, m3: true, coreAsset: true, walletRail: true };

async function setup(now = 1_800_000_000) {
  const fake = new FakeChain({ features, now });
  const owner = Keypair.generate();
  const characterAsset = Keypair.generate().publicKey;
  fake.airdrop(owner.publicKey, 100_000_000n);
  fake.write("Character", characterAddress(fake.programId, characterAsset), { ...zeroAccount("Character"), asset: characterAsset, owner: owner.publicKey, state: 3, level: 1, descent_id: 1n });
  fake.write("WalletRecord", walletRecordAddress(fake.programId, owner.publicKey), { ...zeroAccount("WalletRecord"), wallet: owner.publicKey, living: characterAsset });
  fake.airdrop(purseAddress(fake.programId, owner.publicKey), 100_000_000n);
  await fake.send([createItemCollectionIx(fake.programId, fake.authority)]);
  const record = { descent_id: 1n, input_hash: Buffer.alloc(32), xp_gained: 0, level: 1, first_kills: [], essences: [], bells: 0, floor: 1, death: null,
    items: [{ action: 1, item: { kind: 1, number: 42, pattern: 3, tier: 2 }, descents: 0, place: 0, name: "Find" }] };
  await fake.send([recordDescentIx(fake.programId, fake.authority, characterAsset, owner.publicKey, record, undefined, features)]);
  const asset = itemAddress(fake.programId, characterAsset, 1, 0);
  const market = new MarketService(new CharacterService(fake));
  const buyer = Keypair.generate();
  fake.airdrop(buyer.publicKey, 50_000_000_000n);
  const treasury = decodeAccount("Config", (await fake.getAccount(configAddress(fake.programId)))!).treasury as PublicKey;
  return { fake, owner, characterAsset, asset, market, buyer, treasury };
}
type World = Awaited<ReturnType<typeof setup>>;

async function signSend(w: World, encoded: string, signer: Keypair): Promise<string> {
  const tx = Transaction.from(Buffer.from(encoded, "base64"));
  tx.partialSign(signer);
  return w.fake.sendRaw(tx.serialize());
}
async function list(w: World, price: number, rail: "shards" | "sol" | "usdc"): Promise<void> {
  await signSend(w, await w.market.listItemTx(w.owner.publicKey.toBase58(), w.asset.toBase58(), w.characterAsset.toBase58(), price, "l-1", rail), w.owner);
}
function eventNames(w: World): string[] {
  return (w.fake.history.at(-1)?.events ?? []).map((b64) => {
    const disc = Buffer.from(b64, "base64").subarray(0, 8);
    return ["ItemListed", "ItemBought", "BellClosed", "ItemSold"].find((n) => createHash("sha256").update(`event:${n}`).digest().subarray(0, 8).equals(disc)) ?? "?";
  });
}

test("a SOL listing sells through buy_item: the buyer alone signs, the seller gets price less 5%, the treasury the fee", async () => {
  const w = await setup();
  const price = 2_000_000_000;
  await list(w, price, "sol");
  const listing = decodeAccount("Listing", (await w.fake.getAccount(listingAddress(w.fake.programId, w.asset)))!);
  assert.equal(listing.rail, RAIL.sol);
  const [seller0, treasury0, buyer0] = [await w.fake.balance(w.owner.publicKey), await w.fake.balance(w.treasury), await w.fake.balance(w.buyer.publicKey)];
  const buy = await w.market.buyItemTx(w.buyer.publicKey.toBase58(), w.asset.toBase58());
  assert.deepEqual([buy.rail, buy.price, buy.fee], ["sol", String(price), String(walletFee(BigInt(price)))]);
  const tx = Transaction.from(Buffer.from(buy.transaction, "base64"));
  assert.ok(tx.feePayer?.equals(w.buyer.publicKey), "the buyer pays the fees");
  assert.ok(!tx.signatures.some((s) => s.signature), "no server key signs a wallet-rail purchase");
  await signSend(w, buy.transaction, w.buyer);
  assert.deepEqual(eventNames(w), ["ItemBought"]);
  const fee = walletFee(BigInt(price));
  const rent = 259n * 6960n;   // the 131-byte listing's rent goes back to the seller
  assert.equal(await w.fake.balance(w.owner.publicKey) - seller0, BigInt(price) - fee + rent);
  assert.equal(await w.fake.balance(w.treasury) - treasury0, fee);
  assert.ok(buyer0 - await w.fake.balance(w.buyer.publicKey) >= BigInt(price));
  assert.equal(await w.fake.getAccount(listingAddress(w.fake.programId, w.asset)), null, "the listing is closed");
  assert.deepEqual(w.fake.coreAsset(w.asset), { owner: w.buyer.publicKey, frozen: false });
});

test("a USDC listing sells through buy_item, creating the seller's and treasury's token accounts at the buyer's cost", async () => {
  const w = await setup();
  const price = 25 * Number(USDC_CENT) * 100;   // 25.00 USDC
  await list(w, price, "usdc");
  w.fake.mintUsdc(w.buyer.publicKey, 30_000_000n);
  assert.equal(w.fake.usdcBalance(w.owner.publicKey), null);
  const buy = await w.market.buyItemTx(w.buyer.publicKey.toBase58(), w.asset.toBase58());
  assert.equal(buy.rail, "usdc");
  await signSend(w, buy.transaction, w.buyer);
  const fee = walletFee(BigInt(price));
  assert.deepEqual([w.fake.usdcBalance(w.buyer.publicKey), w.fake.usdcBalance(w.owner.publicKey), w.fake.usdcBalance(w.treasury)],
    [30_000_000n - BigInt(price), BigInt(price) - fee, fee]);
  assert.deepEqual(w.fake.coreAsset(w.asset), { owner: w.buyer.publicKey, frozen: false });
  assert.ok(eventNames(w).includes("ItemBought"));
});

test("the rail's limits, its refusals, and shard listings that keep settle_sale", async () => {
  const w = await setup();
  await assert.rejects(list(w, Number(MIN_PRICE_LAMPORTS) - 1, "sol"), (e: { status?: number }) => e.status === 409);
  await assert.rejects(list(w, Number(USDC_CENT) + 1, "usdc"), (e: { status?: number }) => e.status === 409);
  // The program refuses them too, whatever the server lets through.
  const ix = (price: bigint, rail: number) => listItemIx(w.fake.programId, w.owner.publicKey, w.fake.authority, w.characterAsset, w.asset, price, 1n, rail);
  const sign = async (i: ReturnType<typeof ix>) => {
    const tx = new Transaction({ feePayer: w.fake.authority, recentBlockhash: await w.fake.recentBlockhash() }).add(i);
    tx.partialSign(w.fake.authorityKeypair, w.owner);
    return w.fake.sendRaw(tx.serialize());
  };
  await assert.rejects(sign(ix(MIN_PRICE_LAMPORTS - 1n, RAIL.sol)), (e) => isProgramError(e, "PriceTooLow"));
  await assert.rejects(sign(ix(USDC_CENT * 3n + 5n, RAIL.usdc)), (e) => isProgramError(e, "PriceTooLow"));
  await assert.rejects(sign(ix(100n, 3)), (e) => isProgramError(e, "WrongRail"));
  // A shard listing: buy_item refuses it, settle_sale still sells it.
  await list(w, 100, "shards");
  await assert.rejects(w.market.buyItemTx(w.buyer.publicKey.toBase58(), w.asset.toBase58()), (e: { status?: number }) => e.status === 409);
  await w.fake.send([settleSaleIx(w.fake.programId, w.fake.authority, w.asset, w.buyer.publicKey, w.owner.publicKey)]);
  assert.deepEqual(w.fake.coreAsset(w.asset), { owner: w.buyer.publicKey, frozen: false });
});

test("settle_sale refuses a SOL listing (WrongRail); a build without the rail refuses SOL and USDC listings", async () => {
  const w = await setup();
  await list(w, 2_000_000_000, "sol");
  await assert.rejects(w.fake.send([settleSaleIx(w.fake.programId, w.fake.authority, w.asset, w.buyer.publicKey, w.owner.publicKey)]), (e) => isProgramError(e, "WrongRail"));
  const old = new FakeChain({ features: { ...IDL_FEATURES, m3: true, coreAsset: true } });
  const oldMarket = new MarketService(new CharacterService(old));
  await assert.rejects(oldMarket.listItemTx(w.owner.publicKey.toBase58(), w.asset.toBase58(), w.characterAsset.toBase58(), 2_000_000_000, "x", "sol"),
    (e: { status?: number }) => e.status === 503);
  await assert.rejects(oldMarket.buyItemTx(w.buyer.publicKey.toBase58(), w.asset.toBase58()), (e: { status?: number }) => e.status === 503);
});

test("the season's reaping closes only revealed Bells kept BELL_REAP_BELLS Bells, and a rerun closes nothing", async () => {
  const fake = new FakeChain({ features: { ...features, m2: true }, now: 1_000 * BELL_SECONDS });
  const bells = new BellService(fake, { log: () => {} });
  const seed = (b: number) => createHash("sha256").update(`seed ${b}`).digest();
  // Bells 10, 11 and 12 committed and revealed early in the season, 13 committed but never revealed.
  fake.clock = 9 * BELL_SECONDS;
  for (const b of [10, 11, 12, 13]) await fake.send([commitBellIx(fake.programId, fake.authority, b, createHash("sha256").update(seed(b)).digest())]);
  fake.clock = 20 * BELL_SECONDS;
  for (const b of [10, 11, 12]) await fake.send([revealBellIx(fake.programId, fake.authority, b, seed(b))]);
  // Now Bell 11 + 336 has just come: 10 and 11 are reapable, 12 is too recent, 13 unrevealed.
  fake.clock = (11 + BELL_REAP_BELLS) * BELL_SECONDS;
  const before = await fake.balance(fake.authority);
  const first = await reapBells(bells, { walletRail: true });
  assert.deepEqual(first.closed.map((c) => c.bell), [10, 11]);
  assert.equal(first.kept, 2);
  assert.equal(await fake.getAccount(bellAddress(fake.programId, 10)), null);
  assert.ok(await fake.getAccount(bellAddress(fake.programId, 12)));
  assert.ok(await fake.balance(fake.authority) > before, "the rent comes back to the authority");
  const again = await reapBells(bells, { walletRail: true });
  assert.deepEqual([again.closed, again.kept], [[], 2]);
  await assert.rejects(reapBells(bells, { walletRail: false }), (e: { status?: number }) => e.status === 503);
});

test("deploy's USDC test mint: created once with 6 decimals and the deployer as mint authority, then reused", async () => {
  const { ensureUsdcTestMint, MINT_SIZE } = await import("../../scripts/usdc-mint.ts");
  const payer = Keypair.generate().publicKey;
  const mint = Keypair.generate();
  const made = new Set<string>();
  const sent: { programs: string[]; data: Buffer[] }[] = [];
  const ensure = () => ensureUsdcTestMint(payer, mint, async (size) => size * 10, async (a) => made.has(a.toBase58()),
    async (ixs) => { sent.push({ programs: ixs.map((i) => i.programId.toBase58()), data: ixs.map((i) => i.data) }); made.add(mint.publicKey.toBase58()); return "sig-mint"; });
  assert.deepEqual(await ensure(), { mint: mint.publicKey, signature: "sig-mint" });
  assert.deepEqual(await ensure(), { mint: mint.publicKey });
  assert.equal(sent.length, 1);
  const init = sent[0].data[1];
  assert.deepEqual([sent[0].programs[1], init[0], init[1], new PublicKey(init.subarray(2, 34)).equals(payer), init[34], MINT_SIZE],
    ["TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA", 20, 6, true, 0, 82]);
});
