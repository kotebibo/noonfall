// Shared by the city tests: a server with the city running on a copy of the content data that
// adds the M3 entries sim's later tasks will ship (equipment with patterns, bands.json `gear`,
// grades.json, a material, relics.json) in C7's shapes; characters the tests set by hand behind
// the city's hooks; and small HTTP helpers that sign in as a wallet.

import { copyFileSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { randomUUID } from "node:crypto";
import type { IncomingMessage } from "node:http";
import type { AddressInfo } from "node:net";
import { join } from "node:path";
import { config } from "../../src/config.ts";
import { clearCatalog } from "../../src/city/catalog.ts";
import { clearContent } from "../../src/net/content.ts";
import { resetCityHooks, setCityHooks, type CityCharacter, type CityHooks } from "../../src/city/hooks.ts";
import { createApp, type App } from "../../src/index.ts";
import { installTestSeam, resetTestSeam, tempDir } from "../net/helpers.ts";

const realGame = config.gameDir;

/** A game directory whose data/ is the real content plus C7 M3's equipment, gear, grades and relics. */
export function fixtureGame(): string {
  const dir = tempDir();
  const data = join(dir, "data");
  mkdirSync(data, { recursive: true });
  for (const name of readdirSync(join(realGame, "data"))) if (name.endsWith(".json")) copyFileSync(join(realGame, "data", name), join(data, name));
  const items = JSON.parse(readFileSync(join(data, "items.json"), "utf8"));
  items.body ??= { number: 40, name: "Body", kind: "armour", tier: 1, asset: 0, slot: "body", units: 3, price: 0, weight: 6000, carry: 0, sold: "smithy", patterns: { mail: { number: 2, line: { BON: 1, END: 1 }, weight: 6000 }, leather: { number: 1, line: { AGI: 1 }, weight: 3000 } } };
  items.head ??= { number: 41, name: "Head", kind: "armour", tier: 1, asset: 0, slot: "head", units: 1, price: 0, weight: 1000, carry: 0, sold: "smithy", patterns: { mail: { number: 2, line: { BON: 1 }, weight: 1000 } } };
  items.material_9 ??= { number: 50, name: "Grade-9 material", kind: "material", grade: 9, tier: 1, asset: 0, price: 0, weight: 100, carry: 0 };
  items.material_8 ??= { number: 51, name: "Grade-8 material", kind: "material", grade: 8, tier: 1, asset: 0, price: 0, weight: 100, carry: 0 };
  items.phial ??= { number: 52, name: "Essence Phial", kind: "phial", tier: 1, asset: 0, price: 150_000, weight: 200, carry: 1, sold: "stall" };
  items.riftkey ??= { number: 53, name: "Riftkey", kind: "riftkey", tier: 1, asset: 1, price: 0, weight: 100, carry: 0 };
  // C7 M4 (sim T-121): the Lantern Caves' lordstone.
  items.lordstone_1 ??= { number: 54, name: "Lordstone", kind: "lordstone", floor: 1, tier: 0, asset: 1, price: 0, weight: 500, carry: 1 };
  writeFileSync(join(data, "items.json"), JSON.stringify(items));
  const bands = JSON.parse(readFileSync(join(data, "bands.json"), "utf8"));
  const gear = [
    { base: 10, unit_price: 120, durability: 300, material: 9 },
    { base: 12, unit_price: 600, durability: 400, material: 8 },
    { base: 14, unit_price: 9000, durability: 540, material: 6 },
    { base: 16, unit_price: 90_000, durability: 720, material: 4 },
    { base: 18, unit_price: 900_000, durability: 960, material: 2 },
  ];
  for (let b = 1; b <= 5; b++) bands[String(b)].gear ??= gear[b - 1];
  writeFileSync(join(data, "bands.json"), JSON.stringify(bands));
  const shards = [500_000, 150_000, 50_000, 15_000, 5000, 1500, 400, 100, 20];
  const grades: Record<string, unknown> = {};
  shards.forEach((shard, i) => (grades[String(i + 1)] = { shard, shard_weight: 20, posted: 1000 }));
  writeFileSync(join(data, "grades.json"), JSON.stringify(grades));
  const relics = { rimeseal_ring: { number: 9311, name: "Rimeseal Ring", tier: 4, slot: "trinket", assay: 20_000, life: 80, cooldown: 1800, secret: 0 }, nine: { number: 9, name: "The Ninth", tier: 1, slot: "trinket", assay: 0, life: 80, secret: 1 } };
  writeFileSync(join(data, "relics.json"), JSON.stringify(relics));
  const essences = JSON.parse(readFileSync(join(data, "essences.json"), "utf8"));
  essences.test_warden ??= { number: 90, name: "Vigil Essence", grade: 5, kind: "warden", colours: ["white"], line: {} };
  essences.test_lord ??= { number: 91, name: "Lantern Lord Essence", grade: 2, kind: "lord", colours: ["gold"], line: {} };
  writeFileSync(join(data, "essences.json"), JSON.stringify(essences));
  // C7 M4 (sim T-121, T-122): the two Floor-1 lords in lords.json's shape, Morrowgrim awake in
  // Bell 987,654 (987,654 mod 12 = 6) and Old Hollowmaw in 987,655 (mod 50 = 5); and Floor 2's war
  // camp (T-120) with one relic.
  const lords = {
    morrowgrim: { number: 1, monster: "morrowgrim", name: "Morrowgrim", floor: 1, grade: 6, interval: 12, phase: 6, writ: 3000, enrage: 12_600, leash: 300, essence: "dread", regalia: { id: "grimlight", name: "Grimlight", slot: "trinket", effects: {}, audit: 0, life: 120 } },
    old_hollowmaw: { number: 2, monster: "old_hollowmaw", name: "Old Hollowmaw", floor: 1, grade: 5, interval: 50, phase: 5, writ: 10_000, enrage: 12_600, leash: 300, essence: "abyss", regalia: { id: "hollow_crown", name: "Hollow Crown", slot: "trinket", effects: {}, audit: 0, life: 160 } },
  };
  writeFileSync(join(data, "lords.json"), JSON.stringify(lords));
  const floors = JSON.parse(readFileSync(join(data, "floors.json"), "utf8"));
  for (const f of Object.values(floors) as Record<string, unknown>[]) if (f.number === 2) f.camp ??= { relics: [{ relic: "rimeseal_ring", weight: 1 }] };
  writeFileSync(join(data, "floors.json"), JSON.stringify(floors));
  return dir;
}

export interface CityTest {
  app: App;
  base: string;
  characters: Map<string, CityCharacter>;
  hooks: CityHooks;
  calls: { name: string; args: unknown[] }[];
  close(): Promise<void>;
}

/** A started server with the city on the fixture content; set characters in `characters`. */
export async function cityTest(options: { wall?: () => number; hooks?: Partial<CityHooks> } = {}): Promise<CityTest> {
  installTestSeam();
  (config as unknown as { gameDir: string }).gameDir = fixtureGame();
  clearCatalog();
  clearContent();
  const characters = new Map<string, CityCharacter>();
  const calls: { name: string; args: unknown[] }[] = [];
  const hooks: CityHooks = {
    sessionWallet(req: IncomingMessage) {
      const auth = req.headers["authorization"];
      const text = Array.isArray(auth) ? auth[0] : auth;
      return typeof text === "string" && text.startsWith("Bearer wallet-") ? text.slice(14) : undefined;
    },
    async character(asset) {
      return characters.get(asset) ?? null;
    },
    async wallet(wallet) {
      const mine = [...characters.values()].filter((c) => c.owner === wallet);
      return { living: mine.find((c) => c.state === "alive" || c.state === "descent")?.asset ?? null, characters: mine.map((c) => c.asset) };
    },
    ...options.hooks,
  };
  setCityHooks(hooks);
  const app = createApp({ dataDir: tempDir(), roomsPerMinute: 0, wall: options.wall ?? (() => 987_654 * 1_800_000 + 60_000) });
  await new Promise<void>((listening) => app.server.listen(0, "127.0.0.1", listening));
  const base = `http://127.0.0.1:${(app.server.address() as AddressInfo).port}`;
  return {
    app,
    base,
    characters,
    hooks,
    calls,
    async close() {
      await app.close();
      resetCityHooks();
      resetTestSeam();
      (config as unknown as { gameDir: string }).gameDir = realGame;
      clearCatalog();
      clearContent();
    },
  };
}

export function character(asset: string, owner: string, extra: Partial<CityCharacter> = {}): CityCharacter {
  return { asset, owner, state: "alive", race: "dwarf", class: "vanguard", name: asset, level: 2, essences: [], bellsEntered: 0, ...extra };
}

export interface Answer {
  status: number;
  body: Record<string, unknown> & { error?: string };
}

export async function call(t: CityTest, method: string, path: string, body?: Record<string, unknown>, wallet?: string): Promise<Answer> {
  const res = await fetch(`${t.base}${path}`, {
    method,
    headers: { "content-type": "application/json", ...(wallet ? { authorization: `Bearer wallet-${wallet}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: res.status, body: (await res.json()) as Answer["body"] };
}

/** A POST with a fresh request id (C15). */
export function post(t: CityTest, path: string, body: Record<string, unknown>, wallet: string, request: string = randomUUID()): Promise<Answer> {
  return call(t, "POST", path, { ...body, request }, wallet);
}

export { randomUUID };
