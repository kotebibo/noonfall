// Plays a party's room with headless Godot bots: net's game/net/bot_client.gd (T-041) in every
// slot. The first member's bot opens the room (`--create <rift> --party <n>`) and prints its code;
// `seat` runs then (a pool party's stakes); the others join with `--code`, and the host starts
// once the whole party is in and ready. Everything after that is the server's: the relay, the
// headless re-run, the verdict and the chain writes.
//
// A pool party of one would start before its stake could land, so that room is opened by the
// script over HTTP and its one slot is played by game/net/tests/e2e_bot.gd with the room token.

import { spawn, spawnSync, type ChildProcess } from "node:child_process";
import { readFileSync } from "node:fs";
import { Keypair } from "@solana/web3.js";
import { config } from "../../src/config.ts";
import { riftByNumber } from "../../src/net/content.ts";
import type { Api } from "./world.ts";

export interface Member {
  name: string;
  wallet: string;
  /** The bot's keypair file (bot_client.gd reads it through server/src/net/bot_sign.ts). */
  walletFile: string;
  asset: string;
}

export interface PlayResult {
  code: string | null;
  runId: string | null;
  /** The verdict: verified, rejected, void, or "not started" / "timed out". */
  status: string;
  outcome?: string;
  ticks?: number;
  chainStatus?: string | null;
  reason?: string | null;
  /** Each bot's exit code, in slot order. */
  exits: (number | null)[];
}

/** Runs once the room is open and before any other member joins: a pool party stakes here. */
export type Seat = (code: string) => Promise<void>;

/** What plays a party's room. The scripts use GodotPlayer; the tests their own. */
export interface Player {
  play(api: Api, party: Member[], rift: number, seat?: Seat): Promise<PlayResult>;
}

interface Proc {
  child: ChildProcess;
  done: Promise<{ code: number | null; lines: string[] }>;
  /** Resolves with the first JSON line the bot prints. */
  first: Promise<Record<string, unknown> | null>;
}

export interface GodotOptions {
  godotBin?: string;
  gameDir?: string;
  /** Pilot.decide's patience (0 dodges every telegraph). */
  patience?: number;
  log?: (line: string) => void;
}

/** The Godot console binary answers --version; false when it cannot be started. */
export function godotAvailable(bin = config.godotBin): boolean {
  return spawnSync(bin, ["--version"], { timeout: 20_000 }).status === 0;
}

/** A `-s` script finds class_name scripts only through the class cache, which an import refreshes. */
export function importProject(bin = config.godotBin, gameDir = config.gameDir): void {
  spawnSync(bin, ["--headless", "--path", gameDir, "--import"], { stdio: "ignore", timeout: 600_000 });
}

export class GodotPlayer implements Player {
  #bin: string;
  #gameDir: string;
  #patience: number;
  #log: (line: string) => void;

  constructor(options: GodotOptions = {}) {
    this.#bin = options.godotBin ?? config.godotBin;
    this.#gameDir = options.gameDir ?? config.gameDir;
    this.#patience = options.patience ?? 0;
    this.#log = options.log ?? (() => {});
  }

  #spawn(tag: string, args: string[], timeoutMs: number): Proc {
    const child = spawn(this.#bin, ["--headless", "--path", this.#gameDir, ...args], { stdio: ["ignore", "pipe", "pipe"] });
    const lines: string[] = [];
    let announce: (line: Record<string, unknown> | null) => void = () => {};
    const first = new Promise<Record<string, unknown> | null>((done) => (announce = done));
    const take = (chunk: Buffer) => {
      for (const line of chunk.toString("utf8").split(/\r?\n/)) {
        const text = line.trim();
        // The bots print JSON lines (the room, the report, an error); Godot's banner is left out.
        if (!text.startsWith("{")) continue;
        lines.push(text);
        this.#log(`  [${tag}] ${text}`);
        try {
          announce(JSON.parse(text) as Record<string, unknown>);
        } catch {
          // a line that only looks like JSON
        }
      }
    };
    child.stdout!.on("data", take);
    child.stderr!.on("data", take);
    const timer = setTimeout(() => child.kill(), timeoutMs);
    const done = new Promise<{ code: number | null; lines: string[] }>((resolve) => {
      child.on("error", (err) => lines.push(JSON.stringify({ error: String(err) })));
      child.on("close", (code) => {
        clearTimeout(timer);
        announce(null);
        resolve({ code, lines });
      });
    });
    return { child, done, first };
  }

  #bot(tag: string, base: string, m: Member, extra: string[], timeoutMs: number): Proc {
    return this.#spawn(`${tag} ${m.name}`, ["-s", "res://net/bot_client.gd", "--", "--url", base, "--wallet", m.walletFile, "--patience", String(this.#patience), ...extra], timeoutMs);
  }

  async play(api: Api, party: Member[], rift: number, seat?: Seat): Promise<PlayResult> {
    const info = riftByNumber(rift);
    if (!info) throw new Error(`rift ${rift} is not in the game data`);
    // The rift's time limit at 30 ticks a second, and time for the lobby and the re-run.
    const timeoutMs = Math.ceil((info.timeLimit * 1000) / 30) + 180_000;
    const size = String(party.length);
    let code: string;
    let procs: Proc[];
    if (seat && party.length === 1) {
      const kp = Keypair.fromSecretKey(Uint8Array.from(JSON.parse(readFileSync(party[0].walletFile, "utf8")) as number[]));
      const opened = await api.must("POST", "/api/rooms", { rift, character: party[0].asset, practice: false }, await api.signIn(kp));
      code = opened.code as string;
      await seat(code);
      procs = [this.#spawn(`${code} ${party[0].name}`, ["-s", "res://net/tests/e2e_bot.gd", "--", "--url", api.base, "--room", code, "--token", opened.token as string, "--players", "1", "--timeout", String(Math.ceil(timeoutMs / 1000))], timeoutMs)];
    } else {
      const host = this.#bot("host", api.base, party[0], ["--create", String(rift), "--party", size], timeoutMs);
      const first = await host.first;
      if (!first || typeof first.room !== "string") {
        const { code: exit, lines } = await host.done;
        return { code: null, runId: null, status: "not started", exits: [exit], reason: lines.join(" ") || "the host bot opened no room" };
      }
      code = first.room;
      if (seat) {
        try {
          await seat(code);
        } catch (err) {
          host.child.kill();
          await host.done;
          throw err;
        }
      }
      procs = [host, ...party.slice(1).map((m) => this.#bot(code, api.base, m, ["--code", code, "--party", size], timeoutMs))];
    }
    const ended = await Promise.all(procs.map((p) => p.done));
    const exits = ended.map((p) => p.code);
    const view = await api.call("GET", `/api/rooms/${code}`);
    const runId = typeof view.body?.runId === "string" ? (view.body.runId as string) : null;
    if (!runId) return { code, runId: null, status: "not started", exits, reason: ended.flatMap((p) => p.lines).join(" ") || null };
    return { ...(await verdict(api, runId)), code, exits };
  }
}

/** Waits until the verifier has judged the run and the chain queue has written it. */
export async function verdict(api: Api, runId: string, timeoutMs = config.verifyTimeoutMs + 120_000): Promise<Omit<PlayResult, "code" | "exits">> {
  const deadline = Date.now() + timeoutMs;
  for (;;) {
    const reply = await api.call("GET", `/api/runs/${runId}`);
    const record = reply.body ?? {};
    const judged = reply.status === 200 && record.status !== "pending";
    if ((judged && (record.practice || record.chainStatus === "written")) || Date.now() > deadline) {
      return {
        runId,
        status: judged ? String(record.status) : "timed out",
        outcome: record.result?.outcome,
        ticks: record.result?.ticks,
        chainStatus: record.chainStatus ?? null,
        reason: record.reason ?? record.chainError ?? null,
      };
    }
    await new Promise((wait) => setTimeout(wait, 500));
  }
}
