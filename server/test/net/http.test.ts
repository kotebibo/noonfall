// The server as a client sees it (contract C5 and the socket of C4): a real listening server on
// a free port with its own data and web directories.

import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import { request } from "node:http";
import type { AddressInfo } from "node:net";
import { join } from "node:path";
import { after, before, test } from "node:test";
import { gzipSync } from "node:zlib";
import { WebSocket } from "ws";
import { config } from "../../src/config.ts";
import { createApp, type App, type AppOptions } from "../../src/index.ts";
import { decodeTick, encodeMessage } from "../../src/net/protocol.ts";
import { godotAvailable } from "../../src/net/verify.ts";
import { tempDir } from "./helpers.ts";

const WASM = Buffer.from("\0asm pretend engine ".repeat(50));
const apps: App[] = [];

async function serve(options: AppOptions = {}): Promise<string> {
  const app = createApp({ dataDir: tempDir(), ...options });
  apps.push(app);
  await new Promise<void>((listening) => app.server.listen(0, "127.0.0.1", listening));
  return `http://127.0.0.1:${(app.server.address() as AddressInfo).port}`;
}

let base = "";
let webDir = "";

before(async () => {
  webDir = join(tempDir(), "web");
  mkdirSync(webDir);
  writeFileSync(join(webDir, "index.html"), "<!doctype html><title>Noonfall</title>");
  writeFileSync(join(webDir, "index.wasm"), WASM);
  writeFileSync(join(webDir, "index.wasm.gz"), gzipSync(WASM));
  base = await serve({ webDir, roomsPerMinute: 0 });
});

after(() => Promise.all(apps.map((app) => app.close())));

async function call(path: string, init: { method?: string; body?: string; headers?: Record<string, string> } = {}) {
  const res = await fetch(base + path, { ...init, headers: { "content-type": "application/json", ...init.headers } });
  return { status: res.status, headers: res.headers, body: (await res.json()) as Record<string, unknown> };
}

const post = (path: string, body: unknown) => call(path, { method: "POST", body: JSON.stringify(body) });

/** A raw GET, so a path reaches the server exactly as written (fetch would normalise `..`). */
function rawGet(url: string, path: string): Promise<number> {
  return new Promise((done, fail) => {
    request(`${url}${path}`, (res) => {
      res.resume();
      done(res.statusCode ?? 0);
    })
      .on("error", fail)
      .end();
  });
}

test("health answers with the sim version", async () => {
  const res = await call("/api/health");
  assert.equal(res.status, 200);
  assert.deepEqual(res.body, { ok: true, simVersion: config.simVersion });
  assert.equal(res.headers.get("content-type"), "application/json");
});

test("rooms: create, join and look up, and every refusal is JSON with its status", async () => {
  const made = await post("/api/rooms", { name: "Ana" });
  assert.equal(made.status, 201);
  assert.match(String(made.body.code), /^[A-Z]{4}$/);
  assert.equal(made.body.slot, 0);
  assert.match(String(made.body.token), /^[0-9a-f]{32}$/);
  const code = String(made.body.code);

  const joined = await post(`/api/rooms/${code.toLowerCase()}/join`, { name: "Ben" });
  assert.equal(joined.status, 200);
  assert.equal(joined.body.slot, 1);

  const room = await call(`/api/rooms/${code}`);
  assert.equal(room.status, 200);
  assert.equal(room.body.state, "lobby");
  assert.equal(room.body.runId, null);
  assert.deepEqual(
    (room.body.players as { name: string }[]).map((p) => p.name),
    ["Ana", "Ben"],
  );
  assert.ok(!JSON.stringify(room.body).includes(String(made.body.token)), "no token is ever shown");

  for (const name of ["Cy", "Di", "Eli"]) assert.equal((await post(`/api/rooms/${code}/join`, { name })).status, 200);
  const full = await post(`/api/rooms/${code}/join`, { name: "Fay" });
  assert.deepEqual([full.status, typeof full.body.error], [409, "string"]);
  assert.equal((await post("/api/rooms/ZZZZ/join", {})).status, 404);
  assert.equal((await call("/api/rooms/ZZZZ")).status, 404);
  assert.equal((await post("/api/rooms", { name: 7 })).status, 400);
  assert.equal((await post("/api/rooms", { rift: 99 })).status, 400);
});

test("a body that is not a JSON object is 400, one past the limit is 413", async () => {
  assert.equal((await call("/api/rooms", { method: "POST", body: "not json" })).status, 400);
  assert.equal((await call("/api/rooms", { method: "POST", body: "[1, 2]" })).status, 400);
  const big = await call("/api/rooms", { method: "POST", body: JSON.stringify({ name: "x".repeat(config.maxBodyBytes) }) });
  assert.equal(big.status, 413);
  assert.match(String(big.body.error), /larger than/);
});

test("room creation is limited per address", async () => {
  const limited = await serve({ roomsPerMinute: 2 });
  const create = () => fetch(`${limited}/api/rooms`, { method: "POST", body: "{}" });
  assert.equal((await create()).status, 201);
  assert.equal((await create()).status, 201);
  const refused = await create();
  assert.equal(refused.status, 429);
  assert.ok(Number(refused.headers.get("retry-after")) >= 1);
  assert.match(String(((await refused.json()) as { error: string }).error), /too many rooms/);
});

test("unknown routes are JSON 404s, and /api/pools is answered by the chain lane", async () => {
  assert.equal((await call("/api/nothing")).status, 404);
  assert.equal((await call("/api/runs/0123456789abcdef")).status, 404);
  assert.equal((await call("/api/runs/..%2f..%2fsecret")).status, 404);
  const pools = await fetch(`${base}/api/pools`);
  assert.equal(pools.status, 200);
  assert.ok(Array.isArray(await pools.json()));
});

test("the web build is served from its directory, gzipped when the browser accepts it", async () => {
  const page = await fetch(`${base}/`);
  assert.equal(page.status, 200);
  assert.equal(page.headers.get("content-type"), "text/html; charset=utf-8");
  assert.match(await page.text(), /Noonfall/);

  const zipped = await new Promise<{ encoding?: string; type?: string; length: number }>((done, fail) => {
    request(`${base}/index.wasm`, { headers: { "accept-encoding": "gzip" } }, (res) => {
      let length = 0;
      res.on("data", (chunk: Buffer) => (length += chunk.length));
      res.on("end", () => done({ encoding: res.headers["content-encoding"], type: res.headers["content-type"], length }));
    })
      .on("error", fail)
      .end();
  });
  assert.deepEqual(zipped, { encoding: "gzip", type: "application/wasm", length: gzipSync(WASM).length });

  const plain = await fetch(`${base}/index.wasm`, { headers: { "accept-encoding": "identity" } });
  assert.equal(plain.headers.get("content-encoding"), null);
  assert.ok(Buffer.from(await plain.arrayBuffer()).equals(WASM));

  const etag = plain.headers.get("etag")!;
  assert.equal((await fetch(`${base}/index.wasm`, { headers: { "if-none-match": etag } })).status, 304);
  assert.equal(await rawGet(base, "/../package.json"), 404);
  assert.equal(await rawGet(base, "/%2e%2e/%2e%2e/package.json"), 404);
  assert.equal(await rawGet(base, "/missing.js"), 404);
});

/** Collects a socket's frames and waits for the one a test needs. */
function frames(ws: WebSocket) {
  const seen: { text?: Record<string, unknown>; binary?: Buffer }[] = [];
  const waiters: (() => void)[] = [];
  ws.on("message", (data: Buffer, isBinary: boolean) => {
    seen.push(isBinary ? { binary: data } : { text: JSON.parse(data.toString("utf8")) as Record<string, unknown> });
    for (const wake of waiters.splice(0)) wake();
  });
  return {
    seen,
    async until(match: (frame: (typeof seen)[number]) => boolean): Promise<(typeof seen)[number]> {
      for (;;) {
        const found = seen.find(match);
        if (found) return found;
        await new Promise<void>((wake) => waiters.push(wake));
      }
    },
  };
}

test("the relay socket refuses a bad token, and a solo run starts, ticks and ends over it", async () => {
  const made = await post("/api/rooms", { name: "Solo" });
  const wsBase = base.replace("http", "ws");
  const refused = await new Promise<number>((done) => {
    new WebSocket(`${wsBase}/ws?room=${made.body.code}&token=wrong`).on("unexpected-response", (_req, res) => done(res.statusCode ?? 0));
  });
  assert.equal(refused, 403);

  const ws = new WebSocket(`${wsBase}/ws?room=${made.body.code}&token=${made.body.token}`);
  const inbox = frames(ws);
  await inbox.until((f) => f.text?.t === "lobby");
  assert.deepEqual(inbox.seen[0].text, { t: "hello", room: made.body.code, slot: 0 });
  ws.send(encodeMessage({ t: "ready", ready: true }));
  ws.send(encodeMessage({ t: "start" }));
  const start = (await inbox.until((f) => f.text?.t === "start")).text!;
  const second = await inbox.until((f) => f.binary !== undefined && decodeTick(f.binary, 1).tick === 2);
  assert.equal(decodeTick(second.binary!, 1).mask, 1, "nothing sent, so the record was substituted");

  // Claims a clear the re-run cannot confirm: the run ends, and is judged.
  ws.send(encodeMessage({ t: "over", tick: 2, outcome: "clear" }));
  const end = (await inbox.until((f) => f.text?.t === "end")).text!;
  assert.equal(end.runId, start.runId);
  assert.equal(end.reason, "over");
  ws.close();

  let run = await call(`/api/runs/${start.runId}`);
  for (let tries = 0; run.body.status === "pending" && tries < 200; tries++) {
    await new Promise((wait) => setTimeout(wait, 100));
    run = await call(`/api/runs/${start.runId}`);
  }
  assert.equal(run.status, 200);
  for (const field of ["status", "result", "inputHash", "stateHash", "reason", "tx"]) assert.ok(field in run.body, `C5 field ${field}`);
  assert.equal(run.body.status, "rejected");
  if (godotAvailable()) assert.match(String(run.body.reason), /the clients reported clear at tick 2, the re-run gives running/);
  assert.match(String(run.body.inputHash), /^[0-9a-f]{64}$/);
  assert.equal((await call(`/api/rooms/${made.body.code}`)).body.state, "ended");
});
