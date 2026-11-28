// The loadout: what a character wears and carries into its next descent (contract C15), and the
// C9 `items` it becomes (`loadoutOf`, the C5 seam the chain's sheetOf and beginDescent read).
//
// Sheet order (C9 M3): worn entries in slot order, then the stack on button 1, then button 2,
// then the rest by id, then asset, then wear. Stacks of one id are one entry. The bound kit
// carries no pattern or tier. A pool attempt carries the worn pieces and relics and, in its pack,
// only its rift's `issue` (C7 M3).

import { audit, type SheetItem } from "./audit.ts";
import { buttonable, carryOf, classWeapon, entry, isEquipment, isStack, riftIssue, slotFits, WORN_SLOTS } from "./catalog.ts";
import { refuse } from "./errors.ts";
import type { Registry, RegistryRow } from "./registry.ts";
import { addStack, canonical, countOf, isAsset, isRef, isStackHeld, keyOf, slotsUsed, takeStack, type CityRow, type Held, type Worn } from "./state.ts";

/** The bound kit's pieces of a class: its weapon and plain clothes (never sold, banked or listed). */
export function kitPieces(cls: string | null): Set<string> {
  const out = new Set<string>(["plain_clothes"]);
  const weapon = classWeapon(cls);
  if (weapon) out.add(weapon);
  return out;
}

function pieceItem(row: RegistryRow, extra: Partial<SheetItem>): SheetItem {
  const item: SheetItem = { id: row.id, count: 1, ...extra };
  if (isEquipment(row.id) && row.pattern) {
    item.pattern = row.pattern;
    item.tier = row.tier;
  }
  if (row.durability > 0) item.wear = row.wear;
  if (row.asset) item.asset = row.key;
  if (typeof row.extra.essence === "string") item.essence = row.extra.essence;
  if (typeof row.extra.colour === "string") item.colour = row.extra.colour;
  if (typeof row.extra.rift === "string") item.rift = row.extra.rift;
  return item;
}

/** The C9 items of a city row (`loadoutOf`), and the item assets to freeze, in sheet order. */
export function sheetItems(row: CityRow, registry: Registry, options: { pool?: string | number } = {}): { items: SheetItem[]; assets: string[] } {
  const worn: SheetItem[] = [];
  const buttonOf = new Map<string, number>();
  for (const b of ["1", "2"]) if (row.buttons[b]) buttonOf.set(row.buttons[b], Number(b));
  for (const slot of WORN_SLOTS) {
    const w = row.worn[slot];
    if (!w) continue;
    if ("id" in w) {
      worn.push({ id: w.id, count: 1, slot });
      continue;
    }
    const r = registry.get("ref" in w ? w.ref : w.asset);
    if (!r) continue;
    const item = pieceItem(r, { slot });
    const b = buttonOf.get(r.id);
    if (b && buttonable(r.id)) {
      item.button = b;
      buttonOf.delete(r.id);
    }
    worn.push(item);
  }
  const stacks: SheetItem[] = [];
  const pieces: SheetItem[] = [];
  const pack: Held[] = options.pool !== undefined ? riftIssue(options.pool).map((s) => ({ id: s.id, count: s.count })) : row.pack;
  for (const h of canonical(pack)) {
    if (isStackHeld(h)) stacks.push({ id: h.id, count: h.count });
    else if (options.pool === undefined) {
      const r = registry.get(keyOf(h)!);
      if (r) pieces.push(pieceItem(r, {}));
    }
  }
  const rest: SheetItem[] = [];
  const onButton: SheetItem[] = [];
  for (const s of stacks) {
    const b = buttonOf.get(s.id);
    if (b && buttonable(s.id)) {
      onButton[b - 1] = { ...s, button: b };
      buttonOf.delete(s.id);
    } else rest.push(s);
  }
  for (const p of pieces) {
    const b = buttonOf.get(p.id);
    if (b && buttonable(p.id)) {
      p.button = b;
      onButton[b - 1] = p;
      buttonOf.delete(p.id);
    } else rest.push(p);
  }
  rest.sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0) || (a.asset ?? "").localeCompare(b.asset ?? "") || (a.wear ?? 0) - (b.wear ?? 0));
  const items = [...worn, ...onButton.filter(Boolean), ...rest];
  return { items, assets: items.filter((i) => i.asset).map((i) => i.asset!) };
}

/** The carry refusal of a pack, or null: each id's carry limit and each shared limit (C7 M3). */
export function carryRefusal(pack: Held[]): { limit: number; id: string } | null {
  const shared = new Map<string, { max: number; n: number }>();
  for (const h of canonical(pack)) {
    if (!isStackHeld(h)) continue;
    const { carry, limit } = carryOf(h.id);
    if (carry > 0 && h.count > carry) return { limit: carry, id: h.id };
    if (limit) {
      const s = shared.get(limit.name) ?? { max: limit.max, n: 0 };
      s.n += h.count;
      shared.set(limit.name, s);
      if (limit.max > 0 && s.n > limit.max) return { limit: limit.max, id: limit.name };
    }
  }
  return null;
}

export interface LoadoutBody {
  worn?: Record<string, unknown>;
  pack?: unknown[];
  buttons?: Record<string, unknown>;
}

function parseHeld(v: unknown, where: string): Held {
  if (v && typeof v === "object") {
    const o = v as Record<string, unknown>;
    if (typeof o.ref === "string") return { ref: o.ref };
    if (typeof o.asset === "string") return { asset: o.asset };
    if (typeof o.id === "string") {
      const count = o.count === undefined ? 1 : o.count;
      if (typeof count !== "number" || !Number.isSafeInteger(count) || count < 1) throw refuse.bad(`${where}: count is a whole number above 0`);
      return { id: o.id, count };
    }
  }
  throw refuse.bad(`${where} is {"id", "count"}, {"ref"} or {"asset"}`);
}

/**
 * Applies `PUT loadout` to a row (C15): sets what is worn and carried; every other good the
 * character holds goes to the vault. `freeAssets` are the wallet's item assets it may wear or
 * carry (free in the registry). Returns the new row, or throws the refusal.
 */
export function applyLoadout(row: CityRow, body: LoadoutBody, registry: Registry, freeAssets: Set<string>): CityRow {
  const kit = kitPieces(row.class);
  // Everything the character holds now, apart from the kit and the assets.
  let goods: Held[] = canonical([...row.pack, ...row.vault]);
  const pieces = new Set<string>();
  for (const h of goods) if (isRef(h)) pieces.add(h.ref);
  for (const w of Object.values(row.worn)) if ("ref" in w) pieces.add(w.ref);
  const assets = new Set(freeAssets);
  for (const w of Object.values(row.worn)) if ("asset" in w) assets.add(w.asset);
  for (const h of row.pack) if (isAsset(h)) assets.add(h.asset);
  goods = goods.filter((h) => !isAsset(h));
  for (const w of Object.values(row.worn)) if ("ref" in w) goods.push({ ref: w.ref });

  const used = new Set<string>();
  const take = (key: string, where: string) => {
    if (used.has(key)) throw refuse.bad(`${where}: ${key} is named twice`);
    used.add(key);
    if (key.startsWith("g:")) {
      if (!pieces.has(key)) throw refuse.unknown(`${where}: the character holds no piece ${key}`);
      goods = goods.filter((h) => !(isRef(h) && h.ref === key));
    } else {
      if (!assets.has(key)) {
        const r = registry.get(key);
        throw r && r.wallet === row.wallet ? refuse.held(`${key} is ${r.state}`) : refuse.unknown(`${where}: the wallet holds no free item ${key}`);
      }
    }
  };

  const worn: Record<string, Worn> = {};
  const wornBody = body.worn ?? {};
  if (typeof wornBody !== "object" || Array.isArray(wornBody)) throw refuse.bad("worn is an object of slots");
  for (const [slot, value] of Object.entries(wornBody)) {
    if (!(WORN_SLOTS as readonly string[]).includes(slot)) throw refuse.bad(`${slot} is not a slot`);
    if (value === null) continue;
    const h = parseHeld(value, `worn.${slot}`);
    let id: string;
    if (isStackHeld(h)) {
      if (!kit.has(h.id)) throw refuse.unknown(`worn.${slot}: ${h.id} is not the character's bound kit`);
      id = h.id;
      worn[slot] = { id };
    } else {
      const key = keyOf(h)!;
      take(key, `worn.${slot}`);
      const r = registry.get(key);
      if (!r) throw refuse.unknown(`worn.${slot}: no item ${key}`);
      id = r.id;
      worn[slot] = isRef(h) ? { ref: key } : { asset: key };
    }
    if (!slotFits(slot, id)) throw refuse.audit("ERR_SLOT");
  }
  // The bound weapon and clothes are worn unless replaced.
  for (const k of kit) {
    const e = entry(k);
    const slot = e?.kind === "weapon" ? "weapon" : "body";
    if (!worn[slot] && !(slot in wornBody && wornBody[slot] === null)) worn[slot] = { id: k };
  }

  if (body.pack !== undefined && !Array.isArray(body.pack)) throw refuse.bad("pack is an array");
  let pack: Held[] = [];
  for (const [i, v] of (body.pack ?? []).entries()) {
    const h = parseHeld(v, `pack[${i}]`);
    if (isStackHeld(h)) {
      if (!isStack(h.id)) throw refuse.bad(`pack[${i}]: ${h.id} is not a stack`);
      const left = takeStack(goods, h.id, h.count);
      if (!left) throw refuse.unknown(`pack[${i}]: the character holds only ${countOf(goods, h.id)} ${h.id}`);
      goods = left;
      pack = addStack(pack, h.id, h.count);
    } else {
      take(keyOf(h)!, `pack[${i}]`);
      pack.push(h);
    }
  }
  pack = canonical(pack);
  // The class start's stacks are never banked.
  for (const [id, n] of Object.entries(row.bound)) {
    if (n > 0 && countOf(pack, id) < n) throw refuse.bound();
  }
  const vault = canonical(goods);
  if (slotsUsed(vault) > row.vaultSlots && slotsUsed(vault) > slotsUsed(row.vault)) throw refuse.vaultFull(row.vaultSlots);
  const over = carryRefusal(pack);
  if (over) throw refuse.carry(over.limit, over.id);

  const buttons: Record<string, string> = {};
  const buttonBody = body.buttons ?? {};
  if (typeof buttonBody !== "object" || Array.isArray(buttonBody)) throw refuse.bad("buttons is an object");
  const carried = new Set<string>();
  for (const h of pack) {
    if (isStackHeld(h)) carried.add(h.id);
    else {
      const r = registry.get(keyOf(h)!);
      if (r) carried.add(r.id);
    }
  }
  for (const w of Object.values(worn)) {
    if ("id" in w) continue;
    const r = registry.get("ref" in w ? w.ref : w.asset);
    if (r) carried.add(r.id);
  }
  for (const [b, v] of Object.entries(buttonBody)) {
    if (b !== "1" && b !== "2") throw refuse.bad(`button ${b} is not 1 or 2`);
    if (v === null || v === undefined) continue;
    if (typeof v !== "string" || !carried.has(v)) throw refuse.unknown(`button ${b}: ${String(v)} is not carried`);
    if (!buttonable(v)) throw refuse.audit("ERR_BUTTON");
    if (Object.values(buttons).includes(v)) throw refuse.audit("ERR_BUTTON");
    buttons[b] = v;
  }

  const next: CityRow = { ...row, worn, pack, vault, buttons };
  const code = audit(sheetItems(next, registry).items, 5);
  if (code) throw refuse.audit(code);
  return next;
}
