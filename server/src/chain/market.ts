import { createHash } from "node:crypto";
import { PublicKey, Transaction } from "@solana/web3.js";
import { ChainRefusal, type CharacterService } from "./characters.ts";
import { buyItemIx, createAssociatedTokenIdempotentIx, delistIx, listItemIx, settleSaleIx } from "./instructions.ts";
import { MIN_PRICE_LAMPORTS, RAIL, USDC_CENT, configAddress, decodeAccount, listingAddress, parseKey, walletFee, type RailName } from "./layout.ts";

/** The city makes an eight-byte hexadecimal id; numeric ids are interpreted as decimal. */
export function marketListingId(id: string): bigint {
  const value = /^\d+$/.test(id) ? BigInt(id) : createHash("sha256").update(id).digest().readBigUInt64LE();
  if (value > 0xffff_ffff_ffff_ffffn) throw new ChainRefusal(400, "listing id exceeds u64");
  return value;
}

function key(value: string): PublicKey {
  const result = parseKey(value);
  if (!result) throw new ChainRefusal(400, "invalid public key");
  return result;
}

export class MarketService {
  readonly chain: CharacterService;
  #pending = new Map<string, Promise<unknown>>();

  constructor(chain: CharacterService) { this.chain = chain; }

  async #requireItems(): Promise<void> {
    const features = await this.chain.features();
    if (!features.m3 || !features.coreAsset) throw new ChainRefusal(409, "this build has no M3 item instructions");
  }

  async #serial<T>(asset: string, work: () => Promise<T>): Promise<T> {
    const previous = this.#pending.get(asset);
    const result = (previous ? previous.catch(() => undefined) : Promise.resolve()).then(work);
    this.#pending.set(asset, result);
    try { return await result; }
    finally { if (this.#pending.get(asset) === result) this.#pending.delete(asset); }
  }

  async #signature(asset: PublicKey): Promise<string> {
    const signatures = await this.chain.adapter.signatures(asset);
    const found = signatures.find((entry) => !entry.failed);
    if (!found) throw new ChainRefusal(503, "no confirmed asset signature is available");
    return found.signature;
  }

  async #requireRail(): Promise<void> {
    if (!(await this.chain.features()).walletRail) throw new ChainRefusal(503, "this build of the program has no wallet rail (P7)");
  }

  /**
   * The owner's list_item, co-signed by the authority. `rail` "sol" prices in lamports (at least
   * MIN_PRICE_LAMPORTS) and "usdc" in USDC base units (whole cents, at least one); both need the
   * wallet-rail build (P7). "shards", the default, is C17's and sends no rail to an older build.
   */
  async listItemTx(ownerText: string, assetText: string, characterText: string, price: number, listingId: string, rail: RailName = "shards"): Promise<string> {
    await this.#requireItems();
    if (!Number.isSafeInteger(price) || price < 0) throw new ChainRefusal(400, "invalid price");
    if (!(rail in RAIL)) throw new ChainRefusal(400, "rail is shards, sol or usdc");
    const walletRail = (await this.chain.features()).walletRail === true;
    if (rail !== "shards") await this.#requireRail();
    if (rail === "sol" && BigInt(price) < MIN_PRICE_LAMPORTS) throw new ChainRefusal(409, `a SOL listing is at least ${MIN_PRICE_LAMPORTS} lamports`);
    if (rail === "usdc" && (BigInt(price) < USDC_CENT || BigInt(price) % USDC_CENT !== 0n)) throw new ChainRefusal(409, `a USDC listing is a whole number of cents (${USDC_CENT} base units), at least one`);
    const owner = key(ownerText), asset = key(assetText), character = key(characterText);
    const adapter = this.chain.adapter;
    const ix = listItemIx(adapter.programId, owner, adapter.authority, character, asset, BigInt(price), marketListingId(listingId), walletRail ? RAIL[rail] : undefined);
    const tx = new Transaction({ feePayer: owner, recentBlockhash: await adapter.recentBlockhash() }).add(ix);
    adapter.cosign(tx);
    return tx.serialize({ requireAllSignatures: false, verifySignatures: false }).toString("base64");
  }

  /**
   * The buyer's buy_item for a SOL or USDC listing (P7), unsigned: the buyer pays and signs alone,
   * no server key moves the item. A USDC buy first creates the seller's and the treasury's
   * associated token accounts if they are missing, at the buyer's cost (idempotent).
   */
  async buyItemTx(buyerText: string, assetText: string): Promise<{ transaction: string; rail: RailName; price: string; fee: string }> {
    await this.#requireItems();
    await this.#requireRail();
    const buyer = key(buyerText), asset = key(assetText), adapter = this.chain.adapter;
    const data = await adapter.getAccount(listingAddress(adapter.programId, asset));
    if (!data) throw new ChainRefusal(409, "the asset is not listed");
    const listing = decodeAccount("Listing", data);
    const rail = Number(listing.rail ?? 0);
    if (rail !== RAIL.sol && rail !== RAIL.usdc) throw new ChainRefusal(409, "a shard listing is bought in the city, not by the wallet");
    if ((listing.seller as PublicKey).equals(buyer)) throw new ChainRefusal(409, "the seller cannot buy their own listing");
    const config = await adapter.getAccount(configAddress(adapter.programId));
    if (!config) throw new ChainRefusal(503, "the program has no Config");
    const treasury = decodeAccount("Config", config).treasury as PublicKey;
    const ixs = [];
    let mint: PublicKey | undefined;
    if (rail === RAIL.usdc) {
      mint = adapter.usdcMint;
      if (!mint) throw new ChainRefusal(503, "NOONFALL_USDC_MINT is not set");
      ixs.push(createAssociatedTokenIdempotentIx(buyer, listing.seller as PublicKey, mint), createAssociatedTokenIdempotentIx(buyer, treasury, mint));
    }
    ixs.push(buyItemIx(adapter.programId, buyer, asset, listing.seller as PublicKey, treasury, mint));
    const tx = new Transaction({ feePayer: buyer, recentBlockhash: await adapter.recentBlockhash() }).add(...ixs);
    const price = listing.price as bigint;
    return {
      transaction: tx.serialize({ requireAllSignatures: false, verifySignatures: false }).toString("base64"),
      rail: rail === RAIL.sol ? "sol" : "usdc", price: String(price), fee: String(walletFee(price)),
    };
  }

  async itemState(assetText: string): Promise<{ owner: string; listed: boolean } | null> {
    await this.#requireItems();
    const asset = key(assetText), adapter = this.chain.adapter;
    const [core, listing] = await Promise.all([adapter.coreAsset(asset), adapter.getAccount(listingAddress(adapter.programId, asset))]);
    return core ? { owner: core.owner.toBase58(), listed: listing !== null } : null;
  }

  async settleSale(assetText: string, buyerText: string, listingId: string): Promise<string> {
    await this.#requireItems();
    const asset = key(assetText), buyer = key(buyerText), id = marketListingId(listingId), adapter = this.chain.adapter;
    return this.#serial(asset.toBase58(), async () => {
      const data = await adapter.getAccount(listingAddress(adapter.programId, asset));
      if (!data) {
        const core = await adapter.coreAsset(asset);
        if (core?.owner.equals(buyer)) return this.#signature(asset);
        throw new ChainRefusal(409, "listing is closed and the buyer does not own the asset");
      }
      const listing = decodeAccount("Listing", data);
      if (listing.listing_id !== id) throw new ChainRefusal(409, "listing id does not match");
      return adapter.send([settleSaleIx(adapter.programId, adapter.authority, asset, buyer, listing.seller)]);
    });
  }

  async delist(assetText: string): Promise<string> {
    await this.#requireItems();
    const asset = key(assetText), adapter = this.chain.adapter;
    return this.#serial(asset.toBase58(), async () => {
      const data = await adapter.getAccount(listingAddress(adapter.programId, asset));
      if (!data) {
        const core = await adapter.coreAsset(asset);
        if (core && !core.frozen) return this.#signature(asset);
        throw new ChainRefusal(409, "listing is closed but the asset is missing or frozen");
      }
      const listing = decodeAccount("Listing", data);
      return adapter.send([delistIx(adapter.programId, adapter.authority, asset, listing.seller)]);
    });
  }
}
