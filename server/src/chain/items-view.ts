// The item routes (C5 M3, C16; T-177): GET /api/items/:asset, its metadata.json and image.png,
// and the collection's metadata. Wear, repairs, fade, state, heirloom and appraised come from the
// city's registry (C16, `registryRow`); the owner from the Core asset when the chain is reachable,
// else the registry's wallet. Served with cache-control max-age=60, so wallets and marketplaces
// show the live wear. A burnt item keeps its last values with State Burnt.

import { existsSync, readFileSync } from "node:fs";
import type { IncomingMessage, ServerResponse } from "node:http";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { PublicKey } from "@solana/web3.js";
import { config } from "../config.ts";
import { registryRow } from "../city/city.ts";
import { itemName } from "../city/items.ts";
import { data } from "../city/catalog.ts";
import type { CharacterService } from "./characters.ts";
import { originOf, sendJson } from "./routes.ts";

type Row = NonNullable<ReturnType<typeof registryRow>>;

/** The icons of C8: the configured game's, else this repository's (a data-only game folder has no sprites). */
const REPO_ICONS = fileURLToPath(new URL("../../../game/assets/sprites/icons/", import.meta.url));
const ICONS = () => {
  const configured = join(config.gameDir, "assets", "sprites", "icons");
  return existsSync(configured) ? configured : REPO_ICONS;
};

/** The icon file of C8 for an item (C5): a weapon by family and tier, other equipment by pattern and tier, a relic by number. */
export function iconFile(row: Pick<Row, "kind" | "id" | "pattern" | "tier" | "number" | "appraised">): string | null {
  const have = (name: string) => existsSync(join(ICONS(), name));
  const item = (data("items") as Record<string, Record<string, unknown>>)[row.id] ?? {};
  const candidates: string[] = [];
  if (row.kind === "relic") {
    const relic = (data("relics") as Record<string, Record<string, unknown>>)[row.id] ?? {};
    const secret = relic.secret === 1 || relic.secret === true;
    candidates.push(secret && !row.appraised ? "relic_unknown.png" : `relic_${row.number}.png`, "relic_unknown.png");
  } else if (row.kind === "phial") candidates.push("essence_phial.png");
  else if (row.kind === "riftkey") candidates.push("riftkey.png");
  else if (row.kind === "lordstone") candidates.push("lordstone.png");
  else if (item.kind === "weapon") {
    const family = String(item.family ?? row.id);
    candidates.push(`eq_${family}_t${row.tier}.png`, `eq_${family.split("_")[0]}_t${row.tier}.png`);
  } else if (row.pattern) {
    const p = row.pattern;
    candidates.push(`eq_${p}_t${row.tier}.png`, `eq_${p}_shield_t${row.tier}.png`, `eq_${p}_armour_t${row.tier}.png`, `eq_${p.split("_")[0]}_t${row.tier}.png`);
  }
  return candidates.find(have) ?? null;
}

async function ownerOf(asset: string, row: Row, chain: () => CharacterService | undefined): Promise<string | null> {
  try {
    const service = chain();
    const core = service ? await service.adapter.coreAsset(new PublicKey(asset)) : null;
    if (core) return core.owner.toBase58();
  } catch {
    // No chain configured, or the cluster is unreachable: the registry's wallet.
  }
  return row.wallet;
}

/** The item view of C5 M3. */
export async function itemView(asset: string, chain: () => CharacterService | undefined): Promise<Record<string, unknown> | null> {
  const row = registryRow(asset);
  if (!row || !row.key || row.key !== asset) return null;
  const extra = row as unknown as Record<string, unknown>;
  const view: Record<string, unknown> = {
    asset, owner: await ownerOf(asset, row, chain), kind: row.kind, id: row.id, ...(row.kind === "relic" ? {} : { pattern: row.pattern }),
    tier: row.tier, number: row.number,
    name: itemName({ id: row.id, pattern: row.pattern, tier: row.tier, essence: extra.essence as string | undefined, colour: extra.colour as string | undefined, rift: extra.rift as string | undefined }),
    wear: row.wear, durability: row.durability, repairs: row.repairs, fade: row.fade, state: row.state, heirloom: row.heirloom, appraised: row.appraised,
    origin: row.origin,
  };
  if (row.kind === "phial") Object.assign(view, { essence: extra.essence ?? null, colour: extra.colour ?? null });
  if (row.kind === "riftkey") view.rift = extra.rift ?? null;
  return view;
}

/** The item metadata JSON of C5 M3. */
export function itemMetadata(view: Record<string, unknown>, origin: string): Record<string, unknown> {
  const o = (view.origin ?? {}) as Record<string, unknown>;
  const state = String(view.state);
  const stateName = state === "burnt" ? "Burnt" : state[0]?.toUpperCase() + state.slice(1);
  const foundBy = typeof o.character === "string" ? o.character : "unknown";
  const repairs = Number(view.repairs ?? 0);
  const image = `${origin}/api/items/${view.asset}/image.png`;
  const attributes: { trait_type: string; value: unknown }[] = [{ trait_type: "Kind", value: view.kind }, { trait_type: "Tier", value: view.tier }];
  if (view.kind === "relic") attributes.push({ trait_type: "Relic №", value: view.number });
  else if (view.kind === "phial") attributes.push({ trait_type: "Essence", value: view.essence }, { trait_type: "Colour", value: view.colour });
  else if (view.kind === "riftkey") attributes.push({ trait_type: "Rift", value: view.rift });
  else if (view.pattern) attributes.push({ trait_type: "Pattern", value: view.pattern });
  attributes.push({ trait_type: "Wear", value: view.wear }, { trait_type: "Repairs", value: repairs }, { trait_type: "Found by", value: foundBy },
    { trait_type: "Descent", value: o.descent ?? null }, { trait_type: "State", value: stateName });
  const floor = typeof o.floor === "number" ? ` on Floor ${o.floor}` : "";
  const description = `A tier-${view.tier} ${String(view.name)} found by ${foundBy}${floor}. Wear ${view.wear} of ${view.durability}${repairs === 0 ? "" : repairs === 1 ? ", repaired once" : `, repaired ${repairs} times`}.`;
  return {
    name: view.name, symbol: "NOONFALL", description, image, external_url: `${origin}/#item=${view.asset}`, attributes,
    properties: { category: "image", files: [{ uri: image, type: "image/png" }] },
  };
}

/** The collection's metadata (the `uri` of create_item_collection, CR-009). */
export function collectionMetadata(origin: string): Record<string, unknown> {
  return {
    name: "Noonfall items", symbol: "NOONFALL",
    description: "Item assets of Noonfall: equipment of tier 2 and above, relics, riftkeys, lordstones and essence phials, found in the Hollow and minted to their holders. Their wear is live.",
    image: `${origin}/api/items/collection.png`, external_url: origin,
  };
}

/** `/api/items/*`; false when the path is not one of its routes. */
export async function routeItems(req: IncomingMessage, res: ServerResponse, url: URL, chain: () => CharacterService | undefined): Promise<boolean> {
  const parts = url.pathname.split("/").filter(Boolean);
  if (parts[1] !== "items" || (req.method !== "GET" && req.method !== "HEAD")) return false;
  const origin = originOf(req);
  const cache = { "cache-control": "max-age=60" };
  if (parts.length === 3 && parts[2] === "collection.json") return sendJson(res, 200, collectionMetadata(origin), cache);
  if (parts.length === 3 && parts[2] === "collection.png") {
    const png = readFileSync(join(ICONS(), "relic_unknown.png"));
    res.writeHead(200, { "content-type": "image/png", "content-length": String(png.length), ...cache, "x-content-type-options": "nosniff" });
    res.end(req.method === "HEAD" ? undefined : png);
    return true;
  }
  const asset = parts[2];
  if (!asset) return false;
  const view = await itemView(asset, chain);
  if (!view) return sendJson(res, 404, { error: "no such item" });
  if (parts.length === 3) return sendJson(res, 200, view, cache);
  if (parts.length === 4 && parts[3] === "metadata.json") return sendJson(res, 200, itemMetadata(view, origin), cache);
  if (parts.length === 4 && parts[3] === "image.png") {
    const row = registryRow(asset)!;
    const file = iconFile(row);
    if (!file) return sendJson(res, 404, { error: "no icon for this item" });
    const png = readFileSync(join(ICONS(), file));
    res.writeHead(200, { "content-type": "image/png", "content-length": String(png.length), ...cache, "x-content-type-options": "nosniff" });
    res.end(req.method === "HEAD" ? undefined : png);
    return true;
  }
  return false;
}
