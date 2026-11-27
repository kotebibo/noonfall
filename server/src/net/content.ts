// The parts of the content data (contract C7) the server needs: which rifts exist.
// It reads the same files the simulation reads, so the two can never list different ids.

import { readFileSync } from "node:fs";
import { join } from "node:path";
import { config } from "../config.ts";

type Table = Record<string, Record<string, unknown>>;

const cache = new Map<string, Table>();

function table(name: string): Table {
  let loaded = cache.get(name);
  if (!loaded) {
    loaded = JSON.parse(readFileSync(join(config.gameDir, "data", `${name}.json`), "utf8")) as Table;
    cache.set(name, loaded);
  }
  return loaded;
}

/** The numeric rift ids a run may be started in (the `.nfl` header's rift id). */
export function riftNumbers(): number[] {
  return Object.values(table("rifts")).map((rift) => Number(rift.number));
}

/** Kind, time limit (in ticks) and sealed-rift spoils window for a rift (contract C7). */
export interface RiftInfo {
  number: number;
  kind: "training" | "floor" | "sealed";
  timeLimit: number;
}

/** The rift by its numeric id, or undefined. A sealed rift gives the relay a spoils window to tail. */
export function riftByNumber(number: number): RiftInfo | undefined {
  for (const rift of Object.values(table("rifts"))) {
    if (Number(rift.number) === number) {
      return { number, kind: String(rift.kind ?? "training") as RiftInfo["kind"], timeLimit: Number(rift.time_limit) };
    }
  }
  return undefined;
}
