// The options every demo script takes, and the world they open (T-021).
//
//   --fake                      the in-memory program, kept in <dir>/fake-chain.json between runs
//   --url <rpc>                 a local validator running the program (or devnet with --yes-devnet)
//   --authority <keypair file>  the authority Config names (validator only; or NOONFALL_AUTHORITY_KEYPAIR)
//   --dir <dir>                 the stock, its wallets, the pool seeds (default server/.data/demo, git-ignored)
//   --port <n>                  the in-process server's port (default: a free one)
//   --patience <n>              Pilot.decide's patience for the bots (default 0)
//   --no-import                 skip the Godot import that refreshes the class cache

import { mkdirSync } from "node:fs";
import { resolve } from "node:path";
import { LAMPORTS_PER_SOL } from "@solana/web3.js";
import { config } from "../../src/config.ts";
import type { Demo } from "./flow.ts";
import { GodotPlayer, godotAvailable, importProject, type Player } from "./godot.ts";
import { Stock } from "./stock.ts";
import { DEFAULT_DIR, openChain, startServer } from "./world.ts";

export const COMMON_OPTIONS = {
  fake: { type: "boolean", default: false },
  url: { type: "string" },
  authority: { type: "string" },
  "yes-devnet": { type: "boolean", default: false },
  dir: { type: "string", default: DEFAULT_DIR },
  port: { type: "string", default: "0" },
  host: { type: "string", default: "127.0.0.1" },
  patience: { type: "string", default: "0" },
  "no-import": { type: "boolean", default: false },
} as const;

export interface CommonValues {
  fake?: boolean;
  url?: string;
  authority?: string;
  "yes-devnet"?: boolean;
  dir?: string;
  port?: string;
  host?: string;
  patience?: string;
  "no-import"?: boolean;
}

export const log = (line: string) => console.log(`${new Date().toISOString().slice(11, 19)} ${line}`);

/** SOL as lamports, from "0.5" or "500000000" (more than 1,000 is read as lamports). */
export function lamports(text: string | undefined, fallback: bigint): bigint {
  if (text === undefined) return fallback;
  const n = Number(text);
  if (!Number.isFinite(n) || n < 0) throw new Error(`${text} is not an amount`);
  return n > 1_000 ? BigInt(Math.round(n)) : BigInt(Math.round(n * LAMPORTS_PER_SOL));
}

export function int(text: string | undefined, fallback: number, min = 0, max = Number.MAX_SAFE_INTEGER): number {
  if (text === undefined) return fallback;
  const n = Number(text);
  if (!Number.isInteger(n) || n < min || n > max) throw new Error(`${text} is not a whole number from ${min} to ${max}`);
  return n;
}

/** Opens the chain, the server on it and the stock; `play` also checks that Godot can run the bots. */
export async function openDemo(values: CommonValues, options: { play?: boolean; player?: Player } = {}): Promise<Demo & { close(): Promise<void> }> {
  const dir = resolve(values.dir ?? DEFAULT_DIR);
  mkdirSync(dir, { recursive: true });
  if (options.play && !options.player) {
    if (!godotAvailable()) throw new Error(`cannot start Godot at ${config.godotBin}: set GODOT_BIN to the Godot 4.7.2 console binary`);
    if (!values["no-import"]) {
      log("godot  importing the project (refreshes the class cache the bots need)");
      importProject();
    }
  }
  const chain = await openChain({ dir, fake: values.fake, url: values.url, authority: values.authority, yesDevnet: values["yes-devnet"], log });
  const server = await startServer(chain, { dir, port: int(values.port, 0, 0, 65_535), host: values.host, log: (m) => log(`server ${m}`) });
  log(`chain  ${chain.kind}, program ${chain.adapter.programId.toBase58()}, authority ${chain.adapter.authority.toBase58()}`);
  log(`server ${server.api.base} (data in ${dir})`);
  const demo: Demo = {
    chain,
    server,
    stock: Stock.load(dir),
    player: options.player ?? new GodotPlayer({ patience: int(values.patience, 0, 0, 10_000), log }),
    log,
  };
  let closed = false;
  const close = async () => {
    if (closed) return;
    closed = true;
    chain.save();
    await server.close();
    chain.close();
  };
  // A rehearsal stopped with Ctrl+C keeps what the in-memory program holds.
  process.once("SIGINT", () => void close().finally(() => process.exit(130)));
  return { ...demo, close };
}

/** Runs a script's body and sets the exit code: 0 when it returns true. */
export async function main(body: () => Promise<boolean>): Promise<void> {
  try {
    process.exitCode = (await body()) ? 0 : 1;
  } catch (err) {
    console.error(`demo: ${(err as Error).message}`);
    process.exitCode = 1;
  }
}
