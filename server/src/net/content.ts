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
