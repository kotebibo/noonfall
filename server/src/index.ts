// The Noonfall server: one HTTP server carrying the JSON API of contract C5, the relay's
// WebSocket at /ws (contract C4) and the exported web build, all on the same origin.

import { createReadStream, statSync, type Stats } from "node:fs";
import { createServer, type IncomingMessage, type Server, type ServerResponse } from "node:http";
import { extname, join, resolve, sep } from "node:path";
import { gunzipSync } from "node:zlib";
import { WebSocketServer, type WebSocket } from "ws";
import { chain, handlePoolRequest } from "./chain/hooks.ts";
import { ChainIndexer } from "./chain/indexer.ts";
import { routeItems } from "./chain/items-view.ts";
import { config } from "./config.ts";
import { City, setCity, unsetCity } from "./city/city.ts";
import { isCityPath } from "./city/http.ts";
import { Ledger } from "./city/ledger.ts";
import { installBank } from "./city/bank.ts";
import { installItems } from "./city/forge.ts";
import { installShops } from "./city/shops.ts";
import { installTithe } from "./city/tithe.ts";
import { installRace } from "./city/race.ts";
import { installTemple } from "./city/temple.ts";
import { installGuild, type GuildRooms } from "./city/guild.ts";
import { installMarket } from "./city/market.ts";
import { installWrits } from "./city/writs.ts";
import { backup, ship } from "./db/backup.ts";
import { openDatabase, type Database } from "./db/db.ts";
import { bellAt, bellSchedule, ENTRY_FLOOR, nextBell, postableBells, validBellId } from "./net/bell.ts";
import { BellBook } from "./net/bells.ts";
import { ChainQueue } from "./net/chainQueue.ts";
import { routeCharacterRequest, routeDevRequest, routeLordRequest, seam } from "./net/descent.ts";
import { campRelics, lordById, riftByNumber } from "./net/content.ts";
import { LordBook } from "./net/lords.ts";
import { adminSigned, authorityPublicKey, Flags } from "./net/flags.ts";
import { RateLimit } from "./net/ratelimit.ts";
import { Relay, type Conn } from "./net/relay.ts";
import { roomView, type JoinRequest } from "./net/rooms.ts";
import { RunStore, runView } from "./net/runs.ts";
import { commitment, practiceSeed, serverBellSeed } from "./net/seeds.ts";
import type { Sheet } from "./net/sheets.ts";
import { keptLog, VerifyQueue, type Resim } from "./net/verify.ts";
import { VerifyPool } from "./net/workers.ts";

const MIME: Record<string, string> = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript",
  ".wasm": "application/wasm",
  ".pck": "application/octet-stream",
  ".png": "image/png",
  ".ico": "image/x-icon",
  ".json": "application/json",
  ".ogg": "audio/ogg",
};
/** Control messages and frames are tens of bytes; nothing a client sends comes near this. */
const WS_MAX_PAYLOAD = 1024;
/** A socket holding this much unsent data has stopped reading: drop it rather than buffer a whole run. */
const WS_MAX_BUFFERED = 1024 * 1024;
const WS_PING_MS = 15_000;
const SWEEP_MS = 60_000;
/** How often the seed scheduler commits the next Bells and reveals the past ones (T-058). */
const BELL_SWEEP_MS = 30_000;
/** How often the nightly backup checks whether its hour has come (T-060). */
const BACKUP_CHECK_MS = 10 * 60_000;

/** A refusal with its HTTP status. RoomError has the same shape. */
class HttpError extends Error {
  status: number;
  headers: Record<string, string>;
  constructor(status: number, message: string, headers: Record<string, string> = {}) {
    super(message);
    this.status = status;
    this.headers = headers;
  }
}

function json(res: ServerResponse, status: number, body: unknown, headers: Record<string, string> = {}): void {
  res.writeHead(status, { "content-type": "application/json", "cache-control": "no-store", "x-content-type-options": "nosniff", ...headers });
  res.end(JSON.stringify(body));
}

/** The request's JSON object body; 413 past config.maxBodyBytes. */
function readBody(req: IncomingMessage): Promise<Record<string, unknown>> {
  const max = config.maxBodyBytes;
  const tooLarge = () => new HttpError(413, `the request body is larger than ${max} bytes`, { connection: "close" });
  return new Promise((done, fail) => {
    if (Number(req.headers["content-length"] ?? 0) > max) return fail(tooLarge());
    const chunks: Buffer[] = [];
    let size = 0;
    req.on("data", (chunk: Buffer) => {
      size += chunk.length;
      // An oversized body is read to its end and dropped, so the client sees the 413 rather
      // than a reset; one that keeps coming is cut off.
      if (size <= max) chunks.push(chunk);
      else if (size > 16 * max) req.destroy();
    });
    req.on("end", () => {
      if (size > max) return fail(tooLarge());
      try {
        const parsed: unknown = size ? JSON.parse(Buffer.concat(chunks).toString("utf8")) : {};
        if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) throw new SyntaxError();
        done(parsed as Record<string, unknown>);
      } catch {
        fail(new HttpError(400, "the body must be a JSON object"));
      }
    });
    req.on("close", () => fail(new HttpError(400, "the request was cut off")));
  });
}

function clientAddress(req: IncomingMessage): string {
  if (config.trustProxy) {
    const forwarded = req.headers["x-forwarded-for"];
    const first = (Array.isArray(forwarded) ? forwarded[0] : forwarded)?.split(",")[0]?.trim();
    if (first) return first;
  }
  return req.socket.remoteAddress ?? "unknown";
}

/**
 * Serves a file of the web build. Sends the pre-compressed `.gz` beside a file when the browser
 * accepts gzip (the engine's .wasm shrinks to a quarter). Export file names never change, so
 * every file is revalidated: a stale .pck against a newer server would desynchronise.
 */
function serveStatic(req: IncomingMessage, res: ServerResponse, root: string, pathname: string): boolean {
  let file: string;
  let stats: Stats;
  try {
    const path = decodeURIComponent(pathname);
    file = resolve(root, `.${path.endsWith("/") ? `${path}index.html` : path}`);
    if (!file.startsWith(root + sep)) return false;
    stats = statSync(file);
  } catch {
    return false; // a path that cannot be decoded, or no such file
  }
  if (!stats.isFile()) return false;
  const etag = `W/"${stats.size}-${Math.floor(stats.mtimeMs)}"`;
  const headers: Record<string, string> = { "content-type": MIME[extname(file)] ?? "application/octet-stream", "cache-control": "no-cache", etag, vary: "accept-encoding" };
  if (req.headers["if-none-match"] === etag) {
    res.writeHead(304, headers).end();
    return true;
  }
  let body = file;
  let size = stats.size;
  if (String(req.headers["accept-encoding"] ?? "").includes("gzip")) {
    const zipped = statSync(`${file}.gz`, { throwIfNoEntry: false });
    if (zipped?.isFile()) {
      body = `${file}.gz`;
      size = zipped.size;
      headers["content-encoding"] = "gzip";
    }
  }
  res.writeHead(200, { ...headers, "content-length": String(size) });
  if (req.method === "HEAD") res.end();
  else createReadStream(body).on("error", () => res.destroy()).pipe(res);
  return true;
}

export interface App {
  /** The shard ledger (C14). */
  ledger: Ledger;
  /** Dunmarrow's services (C15 to C19). */
  city: City;
  server: Server;
  relay: Relay;
  store: RunStore;
  bells: BellBook;
  /** The server database (T-060). */
  db: Database;
  /** The program's events, indexed (C5, T-175). */
  indexer: ChainIndexer;
  /** Stops the timers and closes every socket, so a test process can exit. */
  close(): Promise<void>;
}

export interface AppOptions {
  dataDir?: string;
  /** Replaces the headless re-run (tests without Godot); the server's own is the worker pool. */
  resim?: Resim;
  webDir?: string;
  roomsPerMinute?: number;
  /** Unix milliseconds; tests pick the instant a Bell route or a Bell start sees (C12). */
  wall?: () => number;
}

/** Builds the server without listening, so tests and the end-to-end script can pick their own port and directories. */
export function createApp(options: AppOptions = {}): App {
  const dataDir = options.dataDir ?? config.dataDir;
  // One database for the lanes' tables, its migrations applied at start (T-060). The logs stay
  // files under runs/ beside it.
  const db = openDatabase(join(dataDir, "noonfall.db"));
  const store = new RunStore(join(dataDir, "runs"), db);
  // The program's events into the database (C5, T-175): history and the epitaph wall without RPC walks.
  const indexer = new ChainIndexer(db, () => chain());
  const chainQueue = new ChainQueue({ dir: join(dataDir, "chain-queue"), seam: seam(), store });
  const wall = options.wall ?? Date.now;
  // The Bell record and its commit and reveal schedule (C12, T-058). Without a secret no Bell
  // can be seeded, so the scheduler stays off and the Bell routes answer 503.
  const bells = new BellBook({ db, wall, hooks: () => seam() });
  // The verifier (T-061): persistent headless workers when VERIFY_WORKERS > 0, and a durable
  // queue, so a run closed before a restart is still judged after it.
  const pool = !options.resim && config.verifyWorkers > 0 ? new VerifyPool({ dir: join(dataDir, "workers") }) : undefined;
  // The shard ledger (C14): verified descents bank their delvers' shards (T-063).
  const ledger = new Ledger(db, wall, { walletRail: process.env.NOONFALL_WALLET_RAIL === "1" });   // P7: marked faucet credits
  // The city's services, writing through the ledger (C14, C15 to C19).
  const city = new City({ db, ledger, wall, readBody });
  // Each installs its settlement step; their order is C15's: drop and board, goods, items, then deaths.
  installShops(city);
  installItems(city);
  installTithe(city);
  installBank(city);
  installTemple(city);
  installRace(city);
  installMarket(city);
  // The Guild's Tether reaches the relay's rooms, which exist once the relay is built below.
  let guildRooms: GuildRooms | undefined;
  installGuild(city, () => guildRooms);
  // The floor lords' calendar (C13 M4, C15 M4): one reading of the switch per Bell, shared by the
  // Guild's schedule, the writs and the relay's waking stamps.
  const lordBook = new LordBook(db);
  installWrits(city, lordBook, () => guildRooms);
  setCity(city);
  // The pools' anti-bot checks and flags (T-064).
  const flags = new Flags(db);
  const verifier = new VerifyQueue(store, { chain: chainQueue, bells: config.seedSecret ? bells : undefined, ledger, flags, settle: (run) => city.settleRun(run), resim: options.resim ?? pool?.resim });
  // Any run left `pending` from a previous process is voided (with its outbox set) so the
  // chain queue's `resume()` picks it up through `pendingChainOutbox` below, unless its log was
  // closed and only its re-run was waiting. A crash in that very gap is covered by the same
  // scan (contract C5, T-040).
  store.recoverPending(new Set(verifier.stored()));
  chainQueue.resume();
  verifier.resume();
  let bellSweeping: Promise<void> = Promise.resolve();
  const sweepBells = () => {
    if (config.seedSecret) bellSweeping = bells.sweep().catch((err) => console.error("bells: the seed scheduler failed:", err));
    // The city's chain work (record_tithe, condemnations, forfeit burns) is retried on the same beat.
    void city.sweep().catch((err) => console.error("city: the sweep failed:", err));
  };
  sweepBells();
  const relay = new Relay({
    store,
    db,
    chain: chainQueue,
    wall,
    bells: config.seedSecret ? bells : undefined,
    relicMask: (rift) => city.items?.relicMask(rift) ?? 0,
    campMask: (floor) => city.items?.maskOf(campRelics(floor) ?? []) ?? 0,
    lordWakes: (bell, floors) => lordBook.wakings(bell, floors),
    onEnd: (run) => void verifier.enqueue(run),
  });
  guildRooms = {
    get: (code) => relay.rooms.get(code),
    tether: (code) => {
      const room = relay.rooms.get(code);
      if (room) relay.tether(room);
    },
    writ: (code, lord) => {
      const room = relay.rooms.get(code);
      if (room) relay.writ(room, lord);
    },
  };
  const roomLimit = new RateLimit(options.roomsPerMinute ?? config.roomsPerMinute, 60_000);
  const webRoot = resolve(options.webDir ?? config.webDir);

  /** Every wallet that acts on the server, with when it was first and last seen (T-060). */
  const seenWallet = db.prepare("INSERT INTO accounts (wallet, first_seen, last_seen) VALUES (?, ?, ?) ON CONFLICT (wallet) DO UPDATE SET last_seen = excluded.last_seen");

  /** Only the session wallet and its on-chain character may supply a starting sheet. */
  async function resolveJoin(req: IncomingMessage, body: Record<string, unknown>, code?: string): Promise<JoinRequest> {
    const character = typeof body.character === "string" ? body.character : "";
    const wallet = seam().sessionWallet(req) ?? "";
    if (!character) {
      // No character on the body: a room cannot be joined without one (contract C5).
      throw new HttpError(400, "character is required");
    }
    if (!wallet) throw new HttpError(401, "sign in to join a room");
    // C18: a character at the end of grace is barred from Bells until it pays (TITHE_CONDEMN off).
    if (city.tithes?.barred(character)) throw new HttpError(409, "tithe");
    const nowIso = new Date(wall()).toISOString();
    seenWallet.run(wallet, nowIso, nowIso);
    // Joining a room whose party staked in a pool: the character must be in its band (CR-004).
    let band: number | undefined;
    try {
      band = code ? seam().roomPool?.(code.toUpperCase())?.band : undefined;
    } catch (err) {
      throw new HttpError(503, `the room's pool could not be read: ${(err as Error).message}`);
    }
    const view = await seam().checkCharacter(wallet, character, band).catch((err: Error & { status?: number }) => {
      throw new HttpError(err.status ?? 503, err.message);
    });
    if (view.owner !== wallet) throw new HttpError(403, "wallet does not own this character");
    if (view.state !== "alive") throw new HttpError(409, "character is not available for a descent");
    if (view.asset !== character || view.sheet?.asset !== character) throw new HttpError(503, "inconsistent character account");
    const sheet: Sheet = view.sheet;
    return { wallet, character, sheet };
  }

  /** SHA-256 of a Bell's seed (C12), or null while the server has no secret to seed Bells with. */
  function bellCommitment(bell: number): string | null {
    return config.seedSecret ? commitment(serverBellSeed(bell)).toString("hex") : null;
  }

  async function api(req: IncomingMessage, res: ServerResponse, url: URL): Promise<void> {
    const parts = url.pathname.split("/").filter(Boolean);
    const [, resource, id, action] = parts;
    // The city's paths (C5 as amended for M3): /api/city/*, /api/market*, /api/economy/*, a
    // room's Tether, and the city's sub-paths of /api/characters/:asset/ (the shard balance of
    // C14 among them), answered before the chain's /api/characters/*.
    if (isCityPath(parts)) {
      if (!(await city.handle(req, res, url))) json(res, 404, { error: "not found" });
      return;
    }
    // The item routes (C5 M3, T-177): the registry's live wear, the asset's owner.
    if (resource === "items") {
      if (!(await routeItems(req, res, url, () => { try { return chain(); } catch { return undefined; } }))) json(res, 404, { error: "not found" });
      return;
    }
    // The indexer's archive (C5, T-175), before the chain's /api/characters/*.
    if (req.method === "GET" && resource === "characters" && action === "history" && parts.length === 4) {
      json(res, 200, indexer.history(id));
      return;
    }
    if (req.method === "GET" && resource === "epitaphs" && parts.length === 2) {
      json(res, 200, indexer.epitaphs(Number(url.searchParams.get("limit") ?? 50) || 50, url.searchParams.get("before") ?? undefined));
      return;
    }
    if (resource === "session" || resource === "wallets" || resource === "characters" || resource === "guest") {
      if (!(await routeCharacterRequest(req, res, url))) json(res, 404, { error: "not found" });
      return;
    }
    if (resource === "pools") {
      if (!(await handlePoolRequest(req, res, url))) json(res, 404, { error: "not found" });
      return;
    }
    // A lord's world-first record (C5 M4): the chain's, 503 until its hook exists.
    if (resource === "lords" && parts.length === 4 && action === "first") {
      if (!(await routeLordRequest(req, res, url))) json(res, 404, { error: "not found" });
      return;
    }
    // Local play on the in-memory chain only (NOONFALL_CHAIN=fake); 404 everywhere else.
    if (resource === "dev") {
      if (!(await routeDevRequest(req, res, url))) json(res, 404, { error: "not found" });
      return;
    }
    // Flags held for review (T-064), for a request signed by the authority key.
    if (req.method === "GET" && resource === "admin" && id === "flags" && parts.length === 3) {
      const key = authorityPublicKey();
      if (!key) throw new HttpError(503, "the server has no authority key");
      if (!adminSigned(req, key, Math.floor(wall() / 1000))) throw new HttpError(401, "sign the request with the authority key");
      return json(res, 200, { flags: flags.list() });
    }
    // The per-lord switch (C13 M4): keep a lord asleep in every Bell not yet read, or let it wake
    // on its schedule again. Never wakes one off schedule. Signed by the authority key.
    if (req.method === "POST" && resource === "admin" && id === "lords" && parts.length === 4) {
      const key = authorityPublicKey();
      if (!key) throw new HttpError(503, "the server has no authority key");
      if (!adminSigned(req, key, Math.floor(wall() / 1000))) throw new HttpError(401, "sign the request with the authority key");
      const body = await readBody(req);
      if (!lordById(action)) throw new HttpError(404, "no such lord");
      if (typeof body.asleep !== "boolean") throw new HttpError(400, "asleep must be true or false");
      lordBook.setAsleep(action, body.asleep, wall());
      return json(res, 200, { lord: action, asleep: body.asleep });
    }
    if (req.method === "GET" && resource === "health" && parts.length === 2) {
      return json(res, 200, { ok: true, simVersion: config.simVersion });
    }
    // C5 as amended for M2: the Bell whose gate is open, else the next, with its gate, its
    // commitment and the close of each floor it rebuilds.
    if (req.method === "GET" && resource === "bells" && id === "next" && parts.length === 3) {
      const bell = nextBell(wall());
      return json(res, 200, { ...bellSchedule(bell), commitment: bellCommitment(bell) });
    }
    // A Bell's party board (C5 as amended for M2, T-062): its open posts, oldest first.
    if (req.method === "GET" && resource === "bells" && action === "parties" && parts.length === 4) {
      const bell = /^\d{1,10}$/.test(id) ? Number(id) : NaN;
      if (!validBellId(bell)) throw new HttpError(400, "a bell id is a whole number");
      return json(res, 200, relay.parties(bell));
    }
    // A Bell's commitment, and after its reveal its seed and openings (C5 as amended for M2).
    if (req.method === "GET" && resource === "bells" && parts.length === 3) {
      const bell = /^\d{1,10}$/.test(id) ? Number(id) : NaN;
      if (!validBellId(bell)) throw new HttpError(400, "a bell id is a whole number");
      if (!config.seedSecret) throw new HttpError(503, "the server has no SEED_SECRET: no Bell is seeded");
      const view = bells.view(bell);
      return view ? json(res, 200, view) : json(res, 404, { error: "that Bell is not committed yet" });
    }
    if (req.method === "GET" && resource === "rifts" && action === "practice" && parts.length === 4) {
      const rift = /^\d+$/.test(id) ? Number(id) : NaN;
      if (riftByNumber(rift)?.kind !== "sealed") throw new HttpError(404, "no such sealed rift");
      const week = Math.floor(bellAt(wall()) / 336);
      return json(res, 200, { rift, week, seed: practiceSeed(rift, week).toString("hex") });
    }
    if (req.method === "GET" && resource === "ladder" && parts.length === 3) {
      const rift = /^\d+$/.test(id) ? Number(id) : NaN;
      const info = riftByNumber(rift);
      if (info?.kind !== "sealed") throw new HttpError(404, "no such sealed rift");
      const band = Number(url.searchParams.get("band") ?? info.band);
      const week = Number(url.searchParams.get("week") ?? Math.floor(bellAt(wall()) / 336));
      if (!Number.isSafeInteger(band) || band < 1 || !Number.isSafeInteger(week) || week < 0) throw new HttpError(400, "band and week must be whole numbers");
      const clears = store.ladderClears().filter((r) => r.rift === rift && band === info.band && Math.floor(bellAt(Date.parse(r.startedAt)) / 336) === week)
        .map((r) => ({ party: r.players.map((p) => p.character), clearTick: r.result!.clearTick!, deaths: r.result!.deaths, runId: r.id }))
        .sort((a, b) => a.clearTick - b.clearTick || a.runId.localeCompare(b.runId));
      return json(res, 200, { rift, band, week, clears });
    }
    if (req.method === "POST" && resource === "rooms" && parts.length === 2) {
      const wait = roomLimit.take(clientAddress(req));
      if (wait > 0) throw new HttpError(429, `too many rooms from this address; try again in ${wait} s`, { "retry-after": String(wait) });
      const body = await readBody(req);
      if (body.practice !== undefined && typeof body.practice !== "boolean") throw new HttpError(400, "practice must be boolean");
      if (body.ladder !== undefined && typeof body.ladder !== "boolean") throw new HttpError(400, "ladder must be boolean");
      if (body.ladder === true && (body.practice === true || body.bell !== undefined || typeof body.rift !== "number" || riftByNumber(body.rift)?.kind !== "sealed")) throw new HttpError(400, "a ladder room requires a sealed rift and is a real descent");
      if (body.ladder === true && (!Number.isFinite(riftByNumber(body.rift as number)?.timeLimit) || (riftByNumber(body.rift as number)?.timeLimit ?? 0) <= 0)) throw new HttpError(409, "this rift is not ready for a descent");
      // A party post for a Bell (C5 as amended for M2): the current Bell while its gate is open,
      // or the next; any other Bell is 409 "gate". A Bell room has no rift and is never practice.
      let bell: { bell: number; floor: number; solo: boolean } | null = null;
      if (body.bell !== undefined) {
        if (!validBellId(body.bell)) throw new HttpError(400, "bell is a bell id");
        if (body.rift !== undefined) throw new HttpError(400, "a Bell room has no rift");
        if (body.practice === true) throw new HttpError(400, "a Bell room is never practice");
        if (!postableBells(wall()).includes(body.bell)) throw new HttpError(409, "gate");
        if (body.solo !== undefined && typeof body.solo !== "boolean") throw new HttpError(400, "solo must be boolean");
        bell = { bell: body.bell, floor: ENTRY_FLOOR, solo: body.solo === true };
      }
      const joinReq = await resolveJoin(req, body);
      const { room, player } = relay.rooms.create(joinReq, body.rift, body.practice === true, bell, body.ladder === true);
      return json(res, 201, { code: room.code, slot: player.slot, token: player.token });
    }
    if (req.method === "POST" && resource === "rooms" && action === "join" && parts.length === 4) {
      const body = await readBody(req);
      const joinReq = await resolveJoin(req, body, id);
      const { player } = relay.rooms.join(id, joinReq);
      return json(res, 200, { slot: player.slot, token: player.token });
    }
    if (req.method === "GET" && resource === "rooms" && parts.length === 3) {
      const room = relay.rooms.get(id);
      return room ? json(res, 200, roomView(room)) : json(res, 404, { error: "no such room" });
    }
    // The run's log for the public re-run (C5 as amended for M2, T-061): the `.nfl` bytes once
    // the run has ended, sent compressed to a client that takes gzip.
    if (req.method === "GET" && resource === "runs" && action === "log" && parts.length === 4) {
      const record = store.get(id);
      const kept = record && record.end && record.status !== "pending" ? keptLog(store, id) : undefined;
      if (!kept) return json(res, 404, { error: "no log for that run yet" });
      const gzipOk = String(req.headers["accept-encoding"] ?? "").includes("gzip");
      const body = kept.gzip && !gzipOk ? gunzipSync(kept.bytes) : kept.bytes;
      res.writeHead(200, {
        "content-type": "application/octet-stream",
        "content-disposition": `attachment; filename="${id}.nfl"`,
        "cache-control": "public, max-age=86400, immutable",
        "x-content-type-options": "nosniff",
        vary: "accept-encoding",
        ...(kept.gzip && gzipOk ? { "content-encoding": "gzip" } : {}),
        "content-length": String(body.length),
      });
      return void res.end(body);
    }
    if (req.method === "GET" && resource === "runs" && parts.length === 3) {
      const record = store.get(id);
      return record ? json(res, 200, runView(record)) : json(res, 404, { error: "no such run" });
    }
    json(res, 404, { error: "not found" });
  }

  async function handle(req: IncomingMessage, res: ServerResponse): Promise<void> {
    try {
      const url = URL.parse(req.url ?? "/", "http://localhost");
      if (!url) return json(res, 400, { error: "bad request" });
      if (url.pathname === "/api" || url.pathname.startsWith("/api/")) return await api(req, res, url);
      if ((req.method === "GET" || req.method === "HEAD") && serveStatic(req, res, webRoot, url.pathname)) return;
      json(res, 404, { error: "not found" });
    } catch (err) {
      // Errors with a status (HttpError, RoomError) are expected refusals.
      const refusal = err as { status?: unknown; message: string; headers?: Record<string, string> };
      if (res.headersSent) return void res.destroy();
      if (typeof refusal.status === "number") return json(res, refusal.status, { error: refusal.message }, refusal.headers);
      console.error(err);
      json(res, 500, { error: "internal error" });
    }
  }

  const server = createServer((req, res) => void handle(req, res));
  const sockets = new WebSocketServer({ noServer: true, maxPayload: WS_MAX_PAYLOAD });
  /** Sockets that answered the last ping. One that misses a whole interval is dead. */
  const alive = new WeakSet<WebSocket>();

  server.on("upgrade", (req, socket, head) => {
    const url = URL.parse(req.url ?? "/", "http://localhost");
    const code = url?.searchParams.get("room") ?? "";
    const token = url?.searchParams.get("token") ?? "";
    if (url?.pathname !== "/ws" || !relay.admits(code, token)) {
      socket.end("HTTP/1.1 403 Forbidden\r\nConnection: close\r\nContent-Length: 0\r\n\r\n");
      return;
    }
    sockets.handleUpgrade(req, socket, head, (ws) => {
      const conn: Conn = {
        send(data) {
          if (ws.readyState !== ws.OPEN) return;
          if (ws.bufferedAmount > WS_MAX_BUFFERED) return ws.terminate();
          ws.send(data);
        },
        close: (closeCode, reason) => ws.close(closeCode, reason),
      };
      if (!relay.open(code, token, conn)) return;
      alive.add(ws);
      ws.on("pong", () => alive.add(ws));
      ws.on("close", () => relay.closed(conn));
      ws.on("error", () => ws.terminate());
      ws.on("message", (data, isBinary) => {
        try {
          relay.receive(conn, data as Buffer, isBinary);
        } catch (err) {
          // A fault in handling one client's frame must not take every room down with it.
          console.error(err);
          ws.terminate();
        }
      });
    });
  });

  const ping = setInterval(() => {
    for (const ws of sockets.clients) {
      if (!alive.has(ws)) {
        ws.terminate();
        continue;
      }
      alive.delete(ws);
      ws.ping();
    }
  }, WS_PING_MS);
  const sweep = setInterval(() => {
    relay.sweep();
    roomLimit.sweep();
  }, SWEEP_MS);
  const bellSweep = setInterval(sweepBells, BELL_SWEEP_MS);
  // The gate starts ready posts and carries the rest over (T-062).
  const gateClock = setInterval(() => relay.gateTick(), 1000);
  gateClock.unref();
  // The nightly backup: once a day, in its hour, the database snapshot and the logs to
  // config.backupDir, then shipped by config.backupCommand (T-060).
  let backedUpOn = "";
  const nightly = setInterval(() => {
    const now = new Date(wall());
    const day = now.toISOString().slice(0, 10);
    if (!config.backupDir || now.getUTCHours() !== config.backupHour || backedUpOn === day) return;
    backedUpOn = day;
    try {
      const manifest = backup(db, dataDir, config.backupDir);
      console.log(`backup: ${manifest.runs} runs, ${manifest.logs} log files to ${config.backupDir}`);
      void ship(config.backupCommand, config.backupDir).catch((err) => console.error("backup: shipping failed:", err));
    } catch (err) {
      console.error("backup: failed:", err);
    }
  }, BACKUP_CHECK_MS);
  // With a chain, its crank and NOONFALL_INDEXER=1, the indexer catches up every 30 s (and from its
  // cursor after a restart). Off by default until the RPC load is measured on devnet.
  const indexing = process.env.NOONFALL_RPC_URL && process.env.NOONFALL_CRANK !== "0" && process.env.NOONFALL_INDEXER === "1"
    ? setInterval(() => void indexer.sync().catch((err) => console.error(`indexer: ${(err as Error).message}`)), 30_000)
    : undefined;
  indexing?.unref();
  nightly.unref();
  ping.unref();
  sweep.unref();
  bellSweep.unref();

  return {
    ledger,
    city,
    server,
    relay,
    store,
    bells,
    db,
    indexer,
    async close() {
      if (indexing) clearInterval(indexing);
      clearInterval(ping);
      clearInterval(sweep);
      clearInterval(bellSweep);
      clearInterval(gateClock);
      clearInterval(nightly);
      chainQueue.stop();
      for (const ws of sockets.clients) ws.terminate();
      await new Promise<void>((done) => server.close(() => done()));
      // Work already under way finishes before the database closes under it.
      await Promise.allSettled([verifier.close(), chainQueue.drain(), bellSweeping]);
      await pool?.close();
      unsetCity(city);
      db.close();
    },
  };
}

if (import.meta.main) {
  createApp().server.listen(config.port, () => {
    console.log(`Noonfall server on http://localhost:${config.port}  sim version ${config.simVersion}  godot ${config.godotBin}`);
  });
}
