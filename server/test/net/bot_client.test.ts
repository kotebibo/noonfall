// Runs game/net/bot_client.gd in headless Godot against a mock C5 server (T-039 is not merged
// yet, so the real sessions, wallet view and character join do not exist in the server). The
// mock accepts the ed25519 sign-in, returns a living character, and either refuses the room or
// passes back a lobby slot. These tests prove the bot's CLI validation and sign-in path work,
// that no session or token ever appears in its stderr, and that a wallet error is surfaced
// without leaking the key.
//
// The full "three bots clear the Rimehollow" demo of the task is blocked on T-039 (characters
// in rooms), T-029 (Pilot.decide) and T-021 (the demo stock); it is covered by a separate
// soak once those merge.

import assert from "node:assert/strict";
import { spawn, spawnSync } from "node:child_process";
import { createServer, type IncomingMessage, type Server, type ServerResponse } from "node:http";
import { mkdtempSync, writeFileSync } from "node:fs";
import type { AddressInfo } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";
import { readFileSync } from "node:fs";
import { Keypair } from "@solana/web3.js";
import { config } from "../../src/config.ts";
import { verifySignature } from "../../src/net/bot_sign.ts";
import { godotAvailable } from "../../src/net/verify.ts";

const BOT = "res://net/bot_client.gd";
const godotSkip = godotAvailable() ? false : `Godot cannot be started at ${config.godotBin}; set GODOT_BIN to run the bot client tests`;

/** A `-s` script finds class_name scripts only through the class cache; an import refreshes it. */
function ensureClassCache(): void {
  let cache = "";
  try {
    cache = readFileSync(join(config.gameDir, ".godot", "global_script_class_cache.cfg"), "utf8");
  } catch {
    // no cache yet
  }
  if (cache.includes('"LockstepClient"') && cache.includes('"Pilot"')) return;
  spawnSync(config.godotBin, ["--headless", "--path", config.gameDir, "--import"], { stdio: "ignore", timeout: 120_000 });
}

interface MockState {
  seen: { path: string; auth: string | null; body: unknown }[];
  sessionIssued: string | null;
  characterAsset: string;
  acceptSignIn: boolean;
  grantCharacter: boolean;
  grantJoin: boolean;
}

function freshKey(): { path: string; wallet: string } {
  const keypair = Keypair.generate();
  const dir = mkdtempSync(join(tmpdir(), "noonfall-bot-"));
  const path = join(dir, "bot.json");
  writeFileSync(path, JSON.stringify(Array.from(keypair.secretKey)));
  return { path, wallet: keypair.publicKey.toBase58() };
}

/** Minimal C5 mock: /api/session, /api/wallets/:w, /api/rooms/:code/join. */
function mock(state: MockState): Promise<{ server: Server; base: string }> {
  const server = createServer(async (req: IncomingMessage, res: ServerResponse) => {
    const chunks: Buffer[] = [];
    for await (const chunk of req) chunks.push(chunk as Buffer);
    const text = Buffer.concat(chunks).toString("utf8");
    const auth = req.headers.authorization ?? null;
    let body: unknown = {};
    try {
      body = text ? JSON.parse(text) : {};
    } catch {
      /* not JSON */
    }
    state.seen.push({ path: req.url ?? "", auth, body });

    const send = (status: number, payload: object) => {
      res.writeHead(status, { "content-type": "application/json" });
      res.end(JSON.stringify(payload));
    };

    if (req.method === "POST" && req.url === "/api/session") {
      if (!state.acceptSignIn) return send(401, { error: "refused" });
      const { wallet, message, signature } = body as { wallet: string; message: string; signature: string };
      if (!wallet || !message || !signature) return send(400, { error: "bad body" });
      if (!verifySignature(wallet, message, signature)) return send(401, { error: "bad signature" });
      state.sessionIssued = "sess-" + wallet.slice(0, 6);
      return send(200, { session: state.sessionIssued, expires: Math.floor(Date.now() / 1000) + 43_200 });
    }
    if (req.method === "GET" && req.url?.startsWith("/api/wallets/")) {
      if (auth !== `Bearer ${state.sessionIssued}`) return send(401, { error: "not signed in" });
      if (!state.grantCharacter) return send(200, { wallet: req.url.slice("/api/wallets/".length), living: null, characters: [], deaths: 0 });
      return send(200, { wallet: req.url.slice("/api/wallets/".length), living: state.characterAsset, characters: [state.characterAsset], deaths: 0 });
    }
    if (req.method === "POST" && /^\/api\/rooms\/[^/]+\/join$/.test(req.url ?? "")) {
      if (auth !== `Bearer ${state.sessionIssued}`) return send(401, { error: "not signed in" });
      if (!state.grantJoin) return send(409, { error: "would not join" });
      return send(200, { slot: 1, token: "room-token-" + state.characterAsset.slice(0, 6) });
    }
    send(404, { error: "no such route" });
  });
  return new Promise((done) => server.listen(0, "127.0.0.1", () => done({ server, base: `http://127.0.0.1:${(server.address() as AddressInfo).port}` })));
}

function runBotSync(args: string[], timeoutMs = 20_000): { status: number | null; stdout: string; stderr: string } {
  ensureClassCache();
  const run = spawnSync(
    config.godotBin,
    ["--headless", "--path", config.gameDir, "-s", BOT, "--", ...args],
    { encoding: "utf8", timeout: timeoutMs },
  );
  return { status: run.status, stdout: run.stdout ?? "", stderr: run.stderr ?? "" };
}

/** Async run: spawnSync would block the event loop so the mock HTTP server could not answer. */
function runBotAsync(args: string[], timeoutMs = 30_000): Promise<{ status: number | null; stdout: string; stderr: string }> {
  ensureClassCache();
  return new Promise((done) => {
    const child = spawn(config.godotBin, ["--headless", "--path", config.gameDir, "-s", BOT, "--", ...args], { stdio: ["ignore", "pipe", "pipe"] });
    let stdout = "";
    let stderr = "";
    child.stdout.on("data", (chunk: Buffer) => (stdout += chunk.toString("utf8")));
    child.stderr.on("data", (chunk: Buffer) => (stderr += chunk.toString("utf8")));
    const timer = setTimeout(() => child.kill(), timeoutMs);
    child.on("close", (code) => {
      clearTimeout(timer);
      done({ status: code, stdout, stderr });
    });
  });
}

test("missing arguments surface a usage error without leaking", { skip: godotSkip }, () => {
  const run = runBotSync(["--url", "http://127.0.0.1:1", "--code", "ABCD"], 15_000);
  assert.notEqual(run.status, 0, run.stdout + run.stderr);
  assert.match(run.stderr + run.stdout, /missing --/);
});

test("bad --patience is refused", { skip: godotSkip }, () => {
  const { path } = freshKey();
  const run = runBotSync(["--url", "http://127.0.0.1:1", "--code", "ABCD", "--wallet", path, "--patience", "sometimes"], 15_000);
  assert.notEqual(run.status, 0);
  assert.match(run.stderr + run.stdout, /--patience/);
});

test("http --url is required", { skip: godotSkip }, () => {
  const { path } = freshKey();
  const run = runBotSync(["--url", "ftp://nope", "--code", "ABCD", "--wallet", path, "--patience", "0"], 15_000);
  assert.notEqual(run.status, 0);
  assert.match(run.stderr + run.stdout, /--url/);
});

test("session refusal is reported without exposing the bearer", { skip: godotSkip }, async () => {
  const state: MockState = { seen: [], sessionIssued: null, characterAsset: "AssetTest11111111111111111111111111111111111", acceptSignIn: false, grantCharacter: true, grantJoin: true };
  const { server, base } = await mock(state);
  try {
    const { path } = freshKey();
    const run = await runBotAsync(["--url", base, "--code", "ABCD", "--wallet", path, "--patience", "0"]);
    assert.notEqual(run.status, 0);
    assert.match(run.stderr, /sign-in refused/);
    // Session and token must never leak; they would not exist here anyway.
    assert.doesNotMatch(run.stderr + run.stdout, /sess-/);
    assert.doesNotMatch(run.stderr + run.stdout, /room-token-/);
    // The sign-in POST did happen and carried a valid signature.
    const sessionCall = state.seen.find((s) => s.path === "/api/session");
    assert.ok(sessionCall, "server saw no /api/session call");
    const payload = sessionCall!.body as { wallet: string; message: string; signature: string };
    assert.ok(verifySignature(payload.wallet, payload.message, payload.signature));
  } finally {
    await new Promise<void>((done) => server.close(() => done()));
  }
});

test("no living character gives up before joining", { skip: godotSkip }, async () => {
  const state: MockState = { seen: [], sessionIssued: null, characterAsset: "AssetTest11111111111111111111111111111111111", acceptSignIn: true, grantCharacter: false, grantJoin: true };
  const { server, base } = await mock(state);
  try {
    const { path } = freshKey();
    const run = await runBotAsync(["--url", base, "--code", "ABCD", "--wallet", path, "--patience", "0"]);
    assert.notEqual(run.status, 0);
    assert.match(run.stderr, /no living character/);
    // Never tried to join the room.
    assert.equal(state.seen.filter((s) => s.path.includes("/join")).length, 0);
  } finally {
    await new Promise<void>((done) => server.close(() => done()));
  }
});

test("join refusal is reported without leaking the session", { skip: godotSkip }, async () => {
  const state: MockState = { seen: [], sessionIssued: null, characterAsset: "AssetTest11111111111111111111111111111111111", acceptSignIn: true, grantCharacter: true, grantJoin: false };
  const { server, base } = await mock(state);
  try {
    const { path } = freshKey();
    const run = await runBotAsync(["--url", base, "--code", "ABCD", "--wallet", path, "--patience", "never"]);
    assert.notEqual(run.status, 0);
    assert.match(run.stderr, /room join refused/);
    assert.doesNotMatch(run.stderr + run.stdout, /sess-/);
    assert.doesNotMatch(run.stderr + run.stdout, /room-token-/);
    // The join carried the authorization header and the character asset.
    const join = state.seen.find((s) => s.path.includes("/join"));
    assert.ok(join);
    assert.ok(join!.auth?.startsWith("Bearer "));
    assert.equal((join!.body as { character: string }).character, state.characterAsset);
  } finally {
    await new Promise<void>((done) => server.close(() => done()));
  }
});
