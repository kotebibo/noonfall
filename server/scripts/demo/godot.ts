// Plays a party's room with headless Godot bots (T-021, with net's T-041). The room's host slot is
// played by game/net/tests/e2e_bot.gd, which takes the token the room's creation handed back and
// starts the run once the whole party is ready; every other member is game/net/bot_client.gd,
// which signs in with its own wallet file, joins with its living character and plays the
// reference pilot (Pilot.decide). bot_client.gd never opens a room itself, so the host needs the
// token route. Everything after that is the server's: the relay, the headless re-run, the verdict
// and the chain writes.

import { spawn, spawnSync } from "node:child_process";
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

export interface Room {
  code: string;
  /** The host's token: slot 0 is the first member, who opened the room. */
  token: string;
}

export interface PlayResult {
  code: string;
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

/** What plays a room once its party is seated. The scripts use GodotPlayer; the tests their own. */
export interface Player {
  play(api: Api, room: Room, party: Member[], rift: number): Promise<PlayResult>;
}

interface Proc {
  code: number | null;
  lines: string[];
}

export interface GodotOptions {
  godotBin?: string;
  gameDir?: string;
  /** Pilot.decide's patience for the joiners (0 dodges every telegraph). */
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

  #spawn(tag: string, args: string[], timeoutMs: number): Promise<Proc> {
    return new Promise((done) => {
      const child = spawn(this.#bin, ["--headless", "--path", this.#gameDir, ...args], { stdio: ["ignore", "pipe", "pipe"] });
      const lines: string[] = [];
      const take = (chunk: Buffer) => {
        for (const line of chunk.toString("utf8").split(/\r?\n/)) {
          const text = line.trim();
          // The bots print one JSON report (or error) line; Godot's banner and warnings are left out.
          if (text.startsWith("{")) {
            lines.push(text);
            this.#log(`  [${tag}] ${text}`);
          }
        }
      };
      child.stdout.on("data", take);
      child.stderr.on("data", take);
      const timer = setTimeout(() => child.kill(), timeoutMs);
      child.on("error", (err) => lines.push(JSON.stringify({ error: String(err) })));
      child.on("close", (code) => {
        clearTimeout(timer);
        done({ code, lines });
      });
    });
  }

  async play(api: Api, room: Room, party: Member[], rift: number): Promise<PlayResult> {
    const info = riftByNumber(rift);
    if (!info) throw new Error(`rift ${rift} is not in the game data`);
    // The rift's time limit at 30 ticks a second, and time for the lobby and the reconnects.
    const timeoutMs = Math.ceil((info.timeLimit * 1000) / 30) + 120_000;
    const host = this.#spawn(`${room.code} ${party[0].name}`, ["-s", "res://net/tests/e2e_bot.gd", "--", "--url", api.base, "--room", room.code, "--token", room.token, "--players", String(party.length), "--timeout", String(Math.ceil(timeoutMs / 1000))], timeoutMs);
    const joiners = party.slice(1).map((m) =>
      this.#spawn(`${room.code} ${m.name}`, ["-s", "res://net/bot_client.gd", "--", "--url", api.base, "--code", room.code, "--wallet", m.walletFile, "--patience", String(this.#patience)], timeoutMs),
    );
    const procs = await Promise.all([host, ...joiners]);
    const exits = procs.map((p) => p.code);
    const view = await api.call("GET", `/api/rooms/${room.code}`);
    const runId = typeof view.body?.runId === "string" ? (view.body.runId as string) : null;
    if (!runId) return { code: room.code, runId: null, status: "not started", exits, reason: procs.flatMap((p) => p.lines).join(" ") || null };
    return { ...(await verdict(api, runId)), code: room.code, exits };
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
