import { createHash } from "node:crypto";
import { PublicKey, Transaction } from "@solana/web3.js";
import { ChainRefusal, type CharacterService } from "./characters.ts";
import { delistIx, listItemIx, settleSaleIx } from "./instructions.ts";
import { decodeAccount, listingAddress, parseKey } from "./layout.ts";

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

  async listItemTx(ownerText: string, assetText: string, characterText: string, price: number, listingId: string): Promise<string> {
    await this.#requireItems();
    if (!Number.isSafeInteger(price) || price < 0) throw new ChainRefusal(400, "invalid price");
    const owner = key(ownerText), asset = key(assetText), character = key(characterText);
    const adapter = this.chain.adapter;
    const ix = listItemIx(adapter.programId, owner, adapter.authority, character, asset, BigInt(price), marketListingId(listingId));
    const tx = new Transaction({ feePayer: owner, recentBlockhash: await adapter.recentBlockhash() }).add(ix);
    adapter.cosign(tx);
    return tx.serialize({ requireAllSignatures: false, verifySignatures: false }).toString("base64");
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
