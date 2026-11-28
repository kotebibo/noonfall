// Port of Budget.audit in game/sim/budget.gd. The partial check is for city loadouts,
// which do not contain the character's stats, essences or rites.
import { classWeapon, data, regaliaOf } from "./catalog.ts";
import type { SheetItem } from "./audit.ts";

type Dict = Record<string, unknown>;

export interface BudgetSheet {
  items?: SheetItem[];
  stats?: Record<string, number>;
  race?: string;
  class?: string;
  level?: number;
  essences?: { id: string }[];
  rites?: string[];
}

const ESSENCE_NET = [0, 300, 260, 220, 180, 150, 120, 100, 80, 60];
const OFFENCE = new Set(["STR", "CUT", "WGT", "AGI", "LCK", "SOUL", "SRG", "SEN_FIRE", "SEN_COLD", "SEN_LIGHTNING", "SEN_EARTH", "SEN_POISON", "SEN_HOLY", "SEN_DARK"]);

function object(value: unknown): Dict {
  return value !== null && typeof value === "object" && !Array.isArray(value) ? value as Dict : {};
}

function integer(value: unknown, fallback = 0): number {
  return value === undefined || value === null ? fallback : Math.trunc(Number(value));
}

// Content.item checks items before relics, then the regalia in lords.json.
function itemOf(id: string): Dict {
  const item = data("items")[id];
  if (item) return item;
  const relic = data("relics")[id];
  if (relic) return { ...relic, kind: relic.kind ?? "relic" };
  return regaliaOf(id) ?? {};
}

function wornPieces(sheet: BudgetSheet): SheetItem[] {
  const items = sheet.items ?? [];
  const worn = items.filter((item) => item.slot !== undefined).map((item) => ({ ...item }));
  const filled = new Set(worn.map((item) => item.slot));
  const weapon = classWeapon(sheet.class);
  for (const item of items) {
    if (item.slot !== undefined) continue;
    const slot = item.id === weapon ? "weapon" : item.id === "plain_clothes" ? "body" : undefined;
    if (slot && !filled.has(slot)) {
      worn.push({ id: item.id, count: item.count, slot, pattern: "", tier: 0 });
      filled.add(slot);
    }
  }
  return worn;
}

function pieceLine(piece: SheetItem): Record<string, number> {
  const item = itemOf(piece.id);
  const tier = integer(piece.tier);
  const pattern = object(object(item.patterns)[piece.pattern ?? ""]);
  const line: Record<string, number> = {};
  for (const [code, value] of Object.entries(object(pattern.line))) {
    line[code] = integer(value) * tier;
  }
  if (piece.slot === "weapon" && integer(item.hands, 1) === 2 && tier > 0 && Object.keys(pattern).length > 0) {
    const grip = object(object(object(itemOf("grip").patterns).grip).line);
    for (const [code, value] of Object.entries(grip)) {
      line[code] = (line[code] ?? 0) + integer(value) * tier;
    }
  }
  return line;
}

/** Full audit for a sheet; partial=true checks only what the city loadout holds. */
export function budgetAudit(sheet: BudgetSheet, band: number, partial = false): string | null {
  const statsTable = data("stats").stats as unknown as { code: string; bp: number }[];
  const bp = Object.fromEntries(statsTable.map((row) => [row.code, integer(row.bp)]));
  if (!partial) {
    const stats = sheet.stats ?? {};
    let total = 0;
    for (const [code, value] of Object.entries(stats)) total += (bp[code] ?? 0) * integer(value);
    const race = data("races")[sheet.race ?? ""] ?? {};
    const bonFloor = Math.max(10, integer(object(race.floors).BON));
    if (total < 900 || integer(stats.BON) < bonFloor) return "ERR_BASE";
    if (total > 900 + 30 * (integer(sheet.level, 1) - 1)) return "ERR_TRAINING";
    for (const essence of sheet.essences ?? []) {
      const def = data("essences")[essence.id] ?? {};
      let net = 0;
      let positive = 0;
      for (const [code, value] of Object.entries(object(def.line))) {
        const v = (bp[code] ?? 0) * integer(value);
        net += v;
        positive += Math.max(0, v);
      }
      const grade = Math.max(1, Math.min(9, integer(def.grade, 9)));
      let want = ESSENCE_NET[grade];
      if (def.kind === "warden") want = Math.trunc(want * 3 / 2);
      if (net !== want || positive > 2 * want) return "ERR_ESSENCE";
    }
  }
  const b = data("bands")[String(Math.max(1, Math.min(5, integer(band))))] ?? {};
  const bandTier = integer(object(b.gear).tier, 1);
  const rb = object(b.relics);
  let score = 0;
  let top = 0;
  let relics = 0;
  let relicPoints = 0;
  let relicOffence = 0;
  let weaponOffence = 0;
  for (const piece of wornPieces(sheet)) {
    const item = itemOf(piece.id);
    if (item.kind === "relic" || item.kind === "regalia") {
      relics++;
      const values = object(item.audit);
      relicPoints += integer(values.offence) + integer(values.survival);
      relicOffence += integer(values.offence);
      if (integer(item.tier, 4) < integer(rb.best, 4)) return "ERR_RELICS";
      continue;
    }
    const tier = integer(piece.tier);
    if (tier <= 0) continue;
    if (tier > bandTier) return "ERR_GEAR";
    top = Math.max(top, tier);
    let offence = 0;
    for (const [code, value] of Object.entries(pieceLine(piece))) {
      const v = (bp[code] ?? 0) * value;
      score += v;
      if (OFFENCE.has(code) && value > 0) {
        if (piece.slot !== "weapon") return "ERR_GEAR";
        offence += v;
      }
    }
    if (offence > 20 * tier) return "ERR_GEAR";
    weaponOffence += offence;
  }
  if (score > 60 * top) return "ERR_GEAR";
  if (!partial) {
    let riteBp = 0;
    for (const id of sheet.rites ?? []) riteBp += integer(data("rites")[id]?.bp);
    if (riteBp > 180) return "ERR_RITES";
  }
  if (relics > integer(rb.worn, 1) || relicPoints > integer(rb.allowance, 40)) return "ERR_RELICS";
  if (relicOffence > 0 && weaponOffence + relicOffence > integer(b.offence_share, 20)) return "ERR_RELICS";
  return null;
}
