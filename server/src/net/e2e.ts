// The end-to-end check of the whole loop: a real server on a free port, two to five headless
// Godot bots (game/net/tests/e2e_bot.gd) playing one run through the relay, then the headless
// re-run judging the relay's log. A verified run proves, in one go, that inputs travel through
// the relay, that the merged log is what every client applied, and that the re-run reproduces
// every hash the clients reported.
//
//   node server/src/net/e2e.ts [--players 3] [--restart-client] [--descent] [--rift 0|1|2]
//
// With --restart-client one non-host bot is terminated mid-run (after the first HASH tick, so
// the relay has a checkpoint from this slot) and a fresh Godot process is spawned with the same
// room code and token. The relay's reconnect path (contract C4) must replay every closed TICK,
// catch the fresh client up to live, and the run must still verify with every bot ending in the
// same state hash as the re-run.
//
// Prints each bot's report and the run record. Exits 0 only when the run was verified, 2 when
// Godot cannot be started.

import { randomBytes } from "node:crypto";
import { spawn, spawnSync } from "node:child_process";
import { mkdtempSync, rmSync } from "node:fs";
import type { AddressInfo } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { parseArgs } from "node:util";
import { config } from "../config.ts";
import { createApp } from "../index.ts";
import type { RunRecord } from "./runs.ts";
import { godotAvailable } from "./verify.ts";

import { riftByNumber } from "./content.ts";
import { baseline } from "./sheets.ts";
import { setChainSeam } from "./descent.ts";

const CLASSES = ["vanguard", "striker", "ranger"];

interface Bot {
  code: number | null;
  /** The bot's one-line JSON report, if it printed one. */
  report?: Record<string, unknown>;
  stderr: string;
}

/** Runs headless Godot on the project and collects what it printed. */
function godot(args: string[], timeoutMs: number): Promise<Bot> {
  return new Promise((done) => {
    const child = spawn(config.godotBin, ["--headless", "--path", config.gameDir, ...args], { stdio: ["ignore", "pipe", "pipe"] });
    let stdout = "";
    let stderr = "";
    child.stdout.on("data", (chunk: Buffer) => (stdout += chunk.toString("utf8")));
    child.stderr.on("data", (chunk: Buffer) => (stderr += chunk.toString("utf8")));
    const timer = setTimeout(() => child.kill(), timeoutMs);
    child.on("error", (err) => (stderr += String(err)));
    child.on("close", (code) => {
      clearTimeout(timer);
      // Godot prints its banner first; the report is the last line that is a JSON object.
      const line = stdout.split(/\r?\n/).filter((l) => l.startsWith("{")).at(-1);
      done({ code, report: line ? (JSON.parse(line) as Record<string, unknown>) : undefined, stderr });
    });
  });
}

/** The first engine terminates its own process after two hash checkpoints, including on Windows. */
async function restartableGodot(args: string[], timeoutMs: number): Promise<Bot> {
  const first = await godot([...args, "--drop-after-checkpoint"], timeoutMs);
  if (first.report?.droppedAt !== 61) {
    throw new Error(`first client missed its checkpoint (exit ${first.code})`);
  }
  console.log("Restarting slot 1 after tick 61");
  return godot(args, timeoutMs);
}

async function call(base: string, path: string, body?: object): Promise<Record<string, unknown>> {
  const res = await fetch(base + path, body ? { method: "POST", headers: { "content-type": "application/json", authorization: "Bearer " + String((body as {character?: string}).character) }, body: JSON.stringify(body) } : {});
  const data = (await res.json()) as Record<string, unknown>;
  if (!res.ok) throw new Error(`${path}: ${res.status} ${JSON.stringify(data)}`);
  return data;
}

/** Polls the run until the verifier has judged it. */
async function verdict(base: string, runId: string): Promise<RunRecord> {
  const deadline = Date.now() + config.verifyTimeoutMs + 30_000;
  for (;;) {
    const record = (await call(base, `/api/runs/${runId}`)) as unknown as RunRecord;
    if ((record.status !== "pending" && (record.practice || record.chainStatus === "written")) || Date.now() > deadline) return record;
    await new Promise((wait) => setTimeout(wait, 250));
  }
}

async function main(): Promise<number> {
  const { values } = parseArgs({ options: { rift: { type: "string", default: "0" }, players: { type: "string", default: "3" }, "restart-client": { type: "boolean", default: false }, descent: { type: "boolean", default: false } } });
  const rift = riftByNumber(Number(values.rift));
  if (!rift) throw new Error("choose a rift in the current game data");
  const timeoutMs = Math.ceil(rift.timeLimit * 1000 / 30) + 90_000;
  const players = Number(values.players);
  if (!Number.isInteger(players) || players < 1 || players > 5) throw new Error("--players is 1 to 5");
  const restartClient = values["restart-client"] === true;
  if (restartClient && players < 2) throw new Error("--restart-client needs at least 2 players (the host is not restarted)");
  /** The non-host slot whose Godot process is killed and respawned. Host is slot 0. */
  const restartSlot = 1;
  if (!godotAvailable()) {
    console.error(`Cannot start Godot at ${config.godotBin}. Set GODOT_BIN to the Godot 4.7.2 console binary.`);
    return 2;
  }
  // A `-s` script finds class_name scripts (LockstepClient, NetProtocol) only through the class
  // cache, and an import is what refreshes it after scripts are added.
  spawnSync(config.godotBin, ["--headless", "--path", config.gameDir, "--import"], { stdio: "ignore", timeout: 120_000 });

  const dataDir = mkdtempSync(join(tmpdir(), "noonfall-e2e-"));
  // Only this loopback test server admits the scripted fixture characters.
  const descent = values.descent === true;
  if (descent) config.seedSecret = randomBytes(32).toString("hex");
  const fixtureSheets = new Map(Array.from({ length: players }, (_, slot) => {
    const asset = "bot-" + slot;
    const sheet = { ...baseline(CLASSES[slot % CLASSES.length] + "_b1")!, asset };
    if (rift.number === 2) Object.assign(sheet, { level: 1, xp: 0, firstKills: [], essences: [] });
    return [asset, sheet] as const;
  }));
  let locked: string[] = [];
  let written: unknown[] = [];
  setChainSeam({
    sessionWallet: (req) => req.headers.authorization?.replace(/^Bearer /, ""),
    async checkCharacter(wallet, asset) {
      const sheet = fixtureSheets.get(asset);
      if (!sheet || wallet !== asset) throw new Error("unknown test asset");
      return { asset, owner: wallet, state: "alive", level: Number(sheet.level), sheet };
    },
    async beginDescent(lock) {
      locked = lock.characters.slice();
      return locked.map((asset) => fixtureSheets.get(asset)!);
    },
    async onRunVerified(run) {
      written = run.delvers ?? [];
      return ["local-fixture-receipt"];
    },
    async onRunVoid() { return []; },
  });
  const app = createApp({ dataDir, roomsPerMinute: 0 });
  await new Promise<void>((listening) => app.server.listen(0, "127.0.0.1", listening));
  const base = `http://127.0.0.1:${(app.server.address() as AddressInfo).port}`;
  try {
    // Everyone joins over HTTP before any bot connects, so the host bot sees the whole party
    // in the lobby and starts only when all of them are ready.
    const host = await call(base, "/api/rooms", { character: "bot-0", practice: !descent, rift: rift.number });
    const code = String(host.code);
    const tokens = [String(host.token)];
    for (let slot = 1; slot < players; slot++) tokens.push(String((await call(base, `/api/rooms/${code}/join`, { character: `bot-${slot}` })).token));
    console.log(`room ${code}: ${players} bots on ${base}`);

    const started = performance.now();
    const bots = await Promise.all(
      tokens.map((token, slot) => {
        const args = ["-s", "res://net/tests/e2e_bot.gd", "--", "--url", base, "--room", code, "--token", token, "--players", String(players), "--timeout", String(timeoutMs / 1000)];
        if (restartClient && slot === restartSlot) return restartableGodot(args, timeoutMs);
        return godot(args, timeoutMs);
      }),
    );
    console.log(`bots finished after ${Math.round(performance.now() - started)} ms`);
    bots.forEach((bot, slot) => {
      console.log(`bot ${slot}: exit ${bot.code} ${JSON.stringify(bot.report ?? null)}`);
      if (bot.code !== 0) console.log(bot.stderr.split(/\r?\n/).slice(-12).join("\n"));
    });

    const runId = (await call(base, `/api/rooms/${code}`)).runId;
    if (typeof runId !== "string") {
      console.log("NOT VERIFIED: the run never started");
      return 1;
    }
    const record = await verdict(base, runId);
    console.log(JSON.stringify(record, null, 2));
    // The verifier compares the periodic hashes; the final state each bot ended in must match too.
    const drifted = bots.filter((bot) => bot.report?.stateHash !== record.stateHash).length;
    if (drifted > 0) console.log(`${drifted} bot(s) ended in a state the re-run does not reach`);
    if (descent) {
      const recordedAssets = written.map((d) => (d as { asset: string }).asset);
      if (record.chainStatus !== "written" || !record.seedCommit || record.records?.[0] !== "local-fixture-receipt" ||
          JSON.stringify(locked) !== JSON.stringify([...fixtureSheets.keys()]) ||
          JSON.stringify(recordedAssets) !== JSON.stringify(locked)) {
        console.error("The local chain adapter did not receive the complete locked party's results");
        return 1;
      }
      console.log("Delivered " + written.length + " character results to the local chain adapter");
    }
    if (record.status === "verified" && drifted === 0 && bots.every((bot) => bot.code === 0)) {
      if (restartClient) console.log(`RECOVERED: slot ${restartSlot}'s fresh process caught up and reported stateHash ${bots[restartSlot].report?.stateHash}`);
      console.log(`VERIFIED: ${record.result?.outcome} at tick ${record.result?.ticks} (${record.rows} rows in the log), re-run in ${record.verifyMs} ms`);
      return 0;
    }
    console.log(`NOT VERIFIED: ${record.reason ?? "a bot failed"}`);
    return 1;
  } finally {
    await app.close();
    rmSync(dataDir, { recursive: true, force: true });
  }
}

process.exitCode = await main();
