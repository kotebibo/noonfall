// The server's check of a loadout before it becomes a sheet (contract C15): the parts of C9's
// Sheet.check the city can see, and a port of the simulation's Budget.audit, tested on
// docs/vectors/budget.json. `Sim.create` refuses anyway, so a bug here costs a refused start, never
// a wrong result.
//

import { existsSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { budgetAudit } from "./budget.ts";
import { buttonable, entry, isEquipment, patternsOf, slotFits, WORN_SLOTS } from "./catalog.ts";

/** One C9 sheet item (as amended for M3). */
export interface SheetItem {
  id: string;
  count: number;
  slot?: string;
  pattern?: string;
  tier?: number;
  wear?: number;
  asset?: string;
  button?: number;
  essence?: string;
  colour?: string;
  rift?: string;
}

/** The audit's refusal codes the server raises itself (C15 409 `audit`, with `code`). */
export const AUDIT_CODES = ["ERR_SLOT", "ERR_TWO_IN_SLOT", "ERR_TWO_HANDED", "ERR_RELIC_TWICE", "ERR_BUTTON", "ERR_PATTERN", "ERR_ASSET", "ERR_BASE", "ERR_TRAINING", "ERR_ESSENCE", "ERR_GEAR", "ERR_RITES", "ERR_RELICS", "ERR_TOTAL"] as const;

const ASSET_KINDS = new Set(["relic", "riftkey", "phial"]);

/** C9 M3's refusals that the city can check: null when the items pass, else the code. */
export function structuralAudit(items: SheetItem[]): string | null {
  const slots = new Set<string>();
  const relicsWorn = new Set<string>();
  const buttons = new Set<number>();
  for (const item of items) {
    const e = entry(item.id);
    if (!e) return "ERR_SLOT";
    if (item.slot !== undefined) {
      if (!(WORN_SLOTS as readonly string[]).includes(item.slot) || !slotFits(item.slot, item.id)) return "ERR_SLOT";
      if (slots.has(item.slot)) return "ERR_TWO_IN_SLOT";
      slots.add(item.slot);
      if (e.kind === "relic") {
        if (relicsWorn.has(item.id)) return "ERR_RELIC_TWICE";
        relicsWorn.add(item.id);
      }
    }
    if (item.pattern !== undefined && (!isEquipment(item.id) || !patternsOf(item.id).includes(item.pattern))) return "ERR_PATTERN";
    if (item.button !== undefined) {
      if (![1, 2].includes(item.button) || !buttonable(item.id) || buttons.has(item.button)) return "ERR_BUTTON";
      buttons.add(item.button);
    }
    // An asset only on what can be one (C16): equipment of tier 2 to 5, relics, riftkeys, filled phials.
    if (item.asset !== undefined && !(ASSET_KINDS.has(String(e.kind)) || (isEquipment(item.id) && (item.tier ?? 1) >= 2))) return "ERR_ASSET";
  }
  // A two-handed weapon with an offhand.
  const weapon = items.find((i) => i.slot === "weapon");
  const w = weapon ? entry(weapon.id) : undefined;
  if (w && (w.hands === 2 || w.two_handed === 1) && slots.has("offhand")) return "ERR_TWO_HANDED";
  return null;
}

/** Both checks: null when the loadout may become a sheet, else the code of the first refusal. */
export function audit(items: SheetItem[], band = 1): string | null {
  return structuralAudit(items) ?? budgetAudit({ items }, band, true);
}

/** Structural Sheet.check vectors from the simulation. */
export function auditVectors(): { cases: { sheet: { items: SheetItem[] }; band?: number; code: string | null }[] } | undefined {
  const path = fileURLToPath(new URL("../../../docs/vectors/audit.json", import.meta.url));
  return existsSync(path) ? JSON.parse(readFileSync(path, "utf8")) : undefined;
}
