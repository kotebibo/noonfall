// The chain lane's HTTP routes of contract C5: sessions, wallets and characters (and the guest
// funding of CR-001). index.ts hands every request under /api/session, /api/wallets and
// /api/characters to `handleCharacterRequest` in hooks.ts, which lands here.

import { readFileSync } from "node:fs";
import type { IncomingMessage, ServerResponse } from "node:http";
import { join } from "node:path";
import { deflateSync } from "node:zlib";
import { ComputeBudgetProgram, SystemProgram, Transaction } from "@solana/web3.js";
import { config } from "../config.ts";
import { ChainRefusal, type CharacterService } from "./characters.ts";
import { walletItems } from "../city/city.ts";
import { MINT_NEEDS } from "../city/items.ts";
import { parseKey, purseAddress } from "./layout.ts";
import type { Sessions } from "./sessions.ts";
import { metadataJson } from "./sheet.ts";

const MAX_BODY = 4096;

export function sendJson(res: ServerResponse, status: number, body: unknown, headers: Record<string, string> = {}): true {
  res.writeHead(status, { "content-type": "application/json", "cache-control": "no-store", "x-content-type-options": "nosniff", ...headers });
  res.end(JSON.stringify(body));
  return true;
}

/** The request's JSON object body, at most 4 KB. */
export function readJson(req: IncomingMessage): Promise<Record<string, unknown>> {
  return new Promise((done, fail) => {
    const chunks: Buffer[] = [];
    let size = 0;
    req.on("data", (chunk: Buffer) => {
      size += chunk.length;
      if (size <= MAX_BODY) chunks.push(chunk);
      else if (size > 16 * MAX_BODY) req.destroy();
    });
    req.on("end", () => {
      if (size > MAX_BODY) return fail(new ChainRefusal(413, `the request body is larger than ${MAX_BODY} bytes`));
      try {
        const parsed: unknown = size ? JSON.parse(Buffer.concat(chunks).toString("utf8")) : {};
        if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) throw new SyntaxError();
        done(parsed as Record<string, unknown>);
      } catch {
        fail(new ChainRefusal(400, "the body must be a JSON object"));
      }
    });
    req.on("error", () => fail(new ChainRefusal(400, "the request was cut off")));
  });
}

/** The origin the metadata's links use: NOONFALL_PUBLIC_ORIGIN, else the request's own host. */
export function originOf(req: IncomingMessage): string {
  const fixed = process.env.NOONFALL_PUBLIC_ORIGIN;
  if (fixed) return fixed.replace(/\/+$/, "");
  const forwarded = req.headers["x-forwarded-proto"];
  const proto = (Array.isArray(forwarded) ? forwarded[0] : forwarded)?.split(",")[0]?.trim() || "http";
  const host = req.headers.host ?? `localhost:${config.port}`;
  return `${proto === "https" ? "https" : "http"}://${host}`;
}

// ---------------------------------------------------------------- the portrait

let sealedDoor: Buffer | undefined;

/** A 64 × 64 sealed door, drawn here, for a character whose class is not chosen yet. */
export function sealedDoorPng(): Buffer {
  if (sealedDoor) return sealedDoor;
  for (const name of ["portrait_sealed.png", "char_roll_seal.png"]) {
    try {
      sealedDoor = readFileSync(join(config.gameDir, "assets", "sprites", "ui", name));
      return sealedDoor;
    } catch {
      // not drawn yet: fall through to the built-in one
    }
  }
  const size = 64;
  const rows: Buffer[] = [];
  for (let y = 0; y < size; y++) {
    const row = Buffer.alloc(1 + size * 4);
    for (let x = 0; x < size; x++) {
      const arch = (x - 32) ** 2 + (y - 24) ** 2 <= 18 * 18 || (y >= 24 && x >= 14 && x < 50);
      const frame = arch && !((x - 32) ** 2 + (y - 24) ** 2 <= 15 * 15 || (y >= 24 && x >= 17 && x < 47 && y < 61));
      const seam = arch && !frame && x === 32;
      const seal = (x - 32) ** 2 + (y - 38) ** 2 <= 16;
      const rgb = seal ? [200, 150, 60] : frame ? [120, 128, 140] : seam ? [30, 32, 40] : arch ? [56, 60, 72] : [18, 20, 28];
      row.set([...rgb, 255], 1 + x * 4);
    }
    rows.push(row);
  }
  sealedDoor = png(size, size, Buffer.concat(rows));
  return sealedDoor;
}

const CRC_TABLE = Array.from({ length: 256 }, (_, n) => {
  let c = n;
  for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  return c >>> 0;
});

function crc32(bytes: Buffer): number {
  let c = 0xffffffff;
  for (const b of bytes) c = CRC_TABLE[(c ^ b) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function chunk(type: string, data: Buffer): Buffer {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length);
  const body = Buffer.concat([Buffer.from(type, "ascii"), data]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(body));
  return Buffer.concat([len, body, crc]);
}

/** An RGBA PNG from filtered scanlines (each row starts with filter byte 0). */
function png(width: number, height: number, scanlines: Buffer): Buffer {
  const header = Buffer.alloc(13);
  header.writeUInt32BE(width, 0);
  header.writeUInt32BE(height, 4);
  header.set([8, 6, 0, 0, 0], 8);
  return Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), chunk("IHDR", header), chunk("IDAT", deflateSync(scanlines)), chunk("IEND", Buffer.alloc(0))]);
}

/** The portrait of C8 for a race and class, or undefined when it is not drawn. */
export function portraitPng(race: string, cls: string): Buffer | undefined {
  if (!/^[a-z_]+$/.test(race) || !/^[a-z_]+$/.test(cls)) return undefined;
  try {
    return readFileSync(join(config.gameDir, "assets", "sprites", "ui", `portrait_${race}_${cls}.png`));
  } catch {
    return undefined;
  }
}

// ---------------------------------------------------------------- the guest purse (CR-001)

export const GUEST_FUND_LAMPORTS = BigInt(process.env.NOONFALL_GUEST_LAMPORTS ?? 10_000_000);
/** Guest wallets one address may fund an hour: a venue's guests share one public address. */
const GUEST_PER_ADDRESS_PER_HOUR = Number(process.env.NOONFALL_GUEST_PER_HOUR ?? 3);

export class GuestPurse {
  #funded = new Map<string, { lamports: number; signature: string }>();
  #byAddress = new Map<string, number[]>();

  async fund(service: CharacterService, walletText: unknown, address: string): Promise<{ funded: true; lamports: number; signature: string }> {
    const cluster = service.adapter.cluster;
    if (cluster !== "devnet" && cluster !== "localnet" && cluster !== "fake") throw new ChainRefusal(503, `guest wallets are funded on devnet only, not on ${cluster}`);
    const wallet = parseKey(walletText);
    if (!wallet) throw new ChainRefusal(400, "wallet is not a base58 address");
    const done = this.#funded.get(wallet.toBase58());
    if (done) return { funded: true, ...done };
    const now = Date.now();
    const recent = (this.#byAddress.get(address) ?? []).filter((t) => now - t < 3_600_000);
    if (recent.length >= GUEST_PER_ADDRESS_PER_HOUR) throw new ChainRefusal(429, "this address has funded enough guest wallets for an hour");
    const signature = await service.adapter.send([SystemProgram.transfer({ fromPubkey: service.adapter.authority, toPubkey: wallet, lamports: GUEST_FUND_LAMPORTS })]);
    recent.push(now);
    this.#byAddress.set(address, recent);
    const result = { lamports: Number(GUEST_FUND_LAMPORTS), signature };
    this.#funded.set(wallet.toBase58(), result);
    return { funded: true, ...result };
  }
}

// ---------------------------------------------------------------- the router

export interface RouteContext {
  sessions: Sessions;
  /** The character service, or a refusal (503) when the chain is not configured. */
  service: () => CharacterService;
  guest: GuestPurse;
}

function clientAddress(req: IncomingMessage): string {
  if (process.env.TRUST_PROXY === "1") {
    const forwarded = req.headers["x-forwarded-for"];
    const first = (Array.isArray(forwarded) ? forwarded[0] : forwarded)?.split(",")[0]?.trim();
    if (first) return first;
  }
  return req.socket.remoteAddress ?? "unknown";
}

/**
 * Answers /api/session, /api/wallets/*, /api/characters/* and /api/guest/fund. Returns false for
 * a path it does not serve; refusals are answered with their status.
 */
export async function routeCharacters(req: IncomingMessage, res: ServerResponse, url: URL, ctx: RouteContext): Promise<boolean> {
  try {
    return await route(req, res, url, ctx);
  } catch (err) {
    const status = (err as { status?: unknown }).status;
    if (typeof status === "number") return sendJson(res, status, { error: (err as Error).message });
    console.error("chain route failed:", err);
    return sendJson(res, 500, { error: "internal error" });
  }
}

async function route(req: IncomingMessage, res: ServerResponse, url: URL, ctx: RouteContext): Promise<boolean> {
  const parts = url.pathname.split("/").filter(Boolean).map((p) => decodeURIComponent(p));
  if (parts[0] !== "api") return false;
  const [, resource, id, action, extra] = parts;
  const method = req.method ?? "GET";

  if (resource === "session" && parts.length === 2 && method === "POST") {
    const session = ctx.sessions.open(await readJson(req));
    return sendJson(res, 200, { session: session.session, expires: session.expires });
  }

  if (resource === "guest" && id === "fund" && parts.length === 3 && method === "POST") {
    const body = await readJson(req);
    return sendJson(res, 200, await ctx.guest.fund(ctx.service(), body.wallet, clientAddress(req)));
  }

  // The web bridge's guest transactions (T-192): a transaction the server built and the guest
  // signed, sent to the server's own cluster (devnet, or the in-memory program of local play) so
  // the browser needs no RPC of its own. Only a transaction with an instruction of the program,
  // and nothing but the program's, System and Compute Budget instructions, is relayed: never a
  // plain transfer.
  if (resource === "guest" && id === "tx" && parts.length === 3 && method === "POST") {
    const body = await readJson(req);
    if (typeof body.transaction !== "string") throw new ChainRefusal(400, "transaction is base64");
    const service = ctx.service();
    const bytes = Buffer.from(body.transaction, "base64");
    const tx = Transaction.from(bytes);
    const programId = service.adapter.programId;
    const allowed = new Set([programId.toBase58(), SystemProgram.programId.toBase58(), ComputeBudgetProgram.programId.toBase58()]);
    const relayed = tx.instructions.some((ix) => ix.programId.equals(programId)) && tx.instructions.every((ix) => allowed.has(ix.programId.toBase58()));
    if (!relayed) throw new ChainRefusal(400, "only the program's transactions are relayed");
    if (!service.adapter.sendRaw) throw new ChainRefusal(503, "this chain adapter cannot relay a signed transaction");
    return sendJson(res, 200, { signature: await service.adapter.sendRaw(bytes) });
  }

  if (resource === "wallets" && parts.length === 3 && method === "GET") {
    // C5 M3 (T-177): the wallet's items and owed finds from the registry, and its purse.
    const service = ctx.service();
    const view = await service.walletView(id);
    const wallet = parseKey(id)!;
    const purse = purseAddress(service.programId, wallet);
    const lamports = await service.adapter.balance(purse).catch(() => 0n);
    const gift = (await service.features()).bloodlines ? { gift: await service.waitingGift(wallet.toBase58()) } : {};
    return sendJson(res, 200, { ...view, ...walletItems(wallet.toBase58()), purse: { address: purse.toBase58(), lamports: String(lamports), mints: Number(lamports / BigInt(MINT_NEEDS)) }, ...gift });
  }

  if (resource !== "characters" || extra !== undefined) return false;

  if (id === "roll" && parts.length === 3 && method === "POST") {
    const body = await readJson(req);
    return sendJson(res, 200, await ctx.service().rollTransaction(body.wallet));
  }
  if (parts.length === 3 && method === "GET") return sendJson(res, 200, await ctx.service().view(id));
  if (action === "reveal" && method === "POST") {
    await readJson(req).catch(() => ({}));
    return sendJson(res, 202, await ctx.service().reveal(id));
  }
  if (action === "class" && method === "POST") return sendJson(res, 200, await ctx.service().classTransaction(id, await readJson(req)));
  if (action === "train" && method === "POST") return sendJson(res, 200, await ctx.service().trainTransaction(id, await readJson(req)));
  if (action === "heir" && method === "POST") {
    const wallet = ctx.sessions.walletOf(req);
    if (!wallet) throw new ChainRefusal(401, "a session is required");
    const body = await readJson(req);
    return sendJson(res, 200, await ctx.service().nameHeirTransaction(id, wallet, body.heir));
  }
  // C5 M4 (C20, T-163): the owner's bloodline and heart transactions.
  if ((action === "bloodline" || action === "heart") && method === "POST") {
    const wallet = ctx.sessions.walletOf(req);
    if (!wallet) throw new ChainRefusal(401, "a session is required");
    if (action === "bloodline") return sendJson(res, 200, await ctx.service().openBloodlineTx(id, wallet));
    const body = await readJson(req);
    return sendJson(res, 200, await ctx.service().heartTransaction(id, wallet, body.set));
  }
  if (action === "surrender" && method === "POST") {
    const wallet = ctx.sessions.walletOf(req);
    if (!wallet) throw new ChainRefusal(401, "a session is required");
    const body = await readJson(req);
    return sendJson(res, 200, await ctx.service().surrenderTransaction(id, wallet, body.name));
  }
  if (action === "metadata.json" && method === "GET") {
    const service = ctx.service();
    const asset = parseKey(id);
    if (!asset) throw new ChainRefusal(400, "the asset is not a base58 address");
    const account = await service.mustAccount(asset);
    return sendJson(res, 200, metadataJson(account, originOf(req), service.cat), { "cache-control": "max-age=60" });
  }
  if (action === "portrait.png" && (method === "GET" || method === "HEAD")) {
    const service = ctx.service();
    const asset = parseKey(id);
    if (!asset) throw new ChainRefusal(400, "the asset is not a base58 address");
    const account = await service.mustAccount(asset);
    const race = service.cat.races.get(account.race)?.id;
    const cls = service.cat.classes.get(account.class)?.id;
    const image = (account.class !== 0 && race && cls && portraitPng(race, cls)) || sealedDoorPng();
    res.writeHead(200, { "content-type": "image/png", "content-length": String(image.length), "cache-control": "max-age=60", "x-content-type-options": "nosniff" });
    res.end(method === "HEAD" ? undefined : image);
    return true;
  }
  return false;
}
