// Local play without a validator (NOONFALL_CHAIN=fake). The server runs the program's in-memory
// stand-in (fake.ts) instead of a cluster, and answers a few routes under /api/dev/ so wallets
// and scripts on this machine can use it the way they would use a local validator:
//
//   POST /api/dev/rpc          a JSON-RPC subset of a Solana node: getHealth, getVersion, getSlot,
//                              getLatestBlockhash, getBalance, requestAirdrop, sendTransaction
//                              (base64 or base58), getSignatureStatuses
//   POST /api/dev/pools        {rift, band, partySize, entryLamports, closesIn (s), rakeBps?}: create_pool
//   POST /api/dev/clock        {advance: seconds}: the chain's clock moves on (a validator's warp);
//                              settlement runs at once afterwards
//
// None of this exists unless NOONFALL_CHAIN=fake: the routes answer 404 on any other server, and
// the fake is never reachable from a configured cluster. Nothing here is a demo shortcut for a
// real chain: the fake runs the program's rules (C6). Its accounts are kept in
// <DATA_DIR>/chain/fake-chain.json, so a restarted local server still knows its characters.

import { randomBytes } from "node:crypto";
import { mkdirSync, renameSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import type { IncomingMessage, ServerResponse } from "node:http";
import { PublicKey } from "@solana/web3.js";
import { ChainTxError, base58, fromBase58 } from "./adapter.ts";
import type { FakeChain } from "./fake.ts";
import type { PoolService } from "./pools.ts";
import { readJson, sendJson } from "./routes.ts";

/** Slots move on by one this often, like a validator's 400 ms slots, so reveals find their slot. */
const SLOT_MS = 400;

export class DevChain {
  readonly fake: FakeChain;
  readonly pools: () => PoolService;
  /** Seconds the clock was moved ahead of the wall clock by POST /api/dev/clock. */
  offset = 0;
  #timer: ReturnType<typeof setInterval>;
  #stateFile?: string;
  #saved = -1;

  constructor(fake: FakeChain, pools: () => PoolService, stateFile?: string) {
    this.fake = fake;
    this.pools = pools;
    this.#stateFile = stateFile;
    if (fake.clock > this.wallClock()) this.offset = fake.clock - Math.floor(Date.now() / 1000);
    this.fake.clock = this.wallClock();
    this.#timer = setInterval(() => this.tick(), SLOT_MS);
    this.#timer.unref();
  }

  /** Writes the accounts when a transaction or an airdrop changed them since the last save. */
  save(force = false): void {
    if (!this.#stateFile) return;
    const mark = this.fake.history.length;
    if (!force && mark === this.#saved) return;
    this.#saved = mark;
    mkdirSync(dirname(this.#stateFile), { recursive: true });
    writeFileSync(`${this.#stateFile}.tmp`, JSON.stringify(this.fake.exportState()));
    renameSync(`${this.#stateFile}.tmp`, this.#stateFile);
  }

  wallClock(): number {
    return Math.floor(Date.now() / 1000) + this.offset;
  }

  /** One slot on, and the clock up to the wall clock (never backwards). */
  tick(): void {
    this.fake.advanceSlots(1);
    const now = this.wallClock();
    if (now > this.fake.clock) this.fake.clock = now;
    if (this.fake.slot % 5 === 0) this.save();
  }

  stop(): void {
    clearInterval(this.#timer);
  }

  async rpc(method: string, params: unknown[]): Promise<unknown> {
    const context = { slot: this.fake.slot };
    switch (method) {
      case "getHealth":
        return "ok";
      case "getVersion":
        return { "solana-core": "noonfall-fake", "feature-set": 0 };
      case "getSlot":
      case "getBlockHeight":
        return this.fake.slot;
      case "getLatestBlockhash":
        return { context, value: { blockhash: await this.fake.recentBlockhash(), lastValidBlockHeight: this.fake.slot + 150 } };
      case "getBalance":
        return { context, value: Number(await this.fake.balance(new PublicKey(String(params[0])))) };
      case "requestAirdrop": {
        const lamports = BigInt(Math.max(0, Math.min(Number(params[1] ?? 0), 100_000_000_000)));
        this.fake.airdrop(new PublicKey(String(params[0])), lamports);
        this.save(true);
        return base58(randomBytes(64));
      }
      case "sendTransaction": {
        const encoding = (params[1] as { encoding?: string } | undefined)?.encoding ?? "base58";
        const text = String(params[0] ?? "");
        const bytes = encoding === "base64" ? Buffer.from(text, "base64") : fromBase58(text);
        if (!bytes) throw new RpcError(-32602, "the transaction is not base58");
        try {
          return await this.fake.sendRaw(bytes);
        } catch (err) {
          const code = err instanceof ChainTxError ? err.code : undefined;
          throw new RpcError(-32002, `Transaction simulation failed: ${(err as Error).message}`, {
            err: code === undefined ? "InvalidTransaction" : { InstructionError: [0, { Custom: code }] },
            logs: code === undefined ? [] : [`Program log: AnchorError: Error Number: ${code}. ${(err as Error).message}`],
          });
        }
      }
      case "getSignatureStatuses": {
        const wanted = (params[0] as string[] | undefined) ?? [];
        const done = new Set(this.fake.history.map((h) => h.signature));
        return { context, value: wanted.map((s) => (done.has(s) ? { slot: this.fake.slot, confirmations: null, err: null, confirmationStatus: "finalized" } : null)) };
      }
      default:
        throw new RpcError(-32601, `the local chain does not answer ${method}`);
    }
  }

  async handle(req: IncomingMessage, res: ServerResponse, url: URL): Promise<boolean> {
    const parts = url.pathname.split("/").filter(Boolean);
    if (req.method !== "POST" || parts.length !== 3) return false;
    const body = await readJson(req);
    if (parts[2] === "rpc") {
      const id = body.id ?? null;
      try {
        const result = await this.rpc(String(body.method ?? ""), Array.isArray(body.params) ? body.params : []);
        return sendJson(res, 200, { jsonrpc: "2.0", id, result });
      } catch (err) {
        const e = err instanceof RpcError ? err : new RpcError(-32603, (err as Error).message);
        return sendJson(res, 200, { jsonrpc: "2.0", id, error: { code: e.code, message: e.message, data: e.data } });
      }
    }
    if (parts[2] === "pools") {
      const closesIn = Number(body.closesIn ?? 600);
      const created = await this.pools().create({
        rift: Number(body.rift ?? 1),
        band: Number(body.band ?? 1),
        partySize: Number(body.partySize ?? 3),
        entryLamports: BigInt(String(body.entryLamports ?? 50_000_000)),
        closesTs: this.fake.clock + Math.max(60, Math.floor(closesIn)),
        rakeBps: body.rakeBps === undefined ? undefined : Number(body.rakeBps),
      });
      return sendJson(res, 200, created);
    }
    if (parts[2] === "clock") {
      const advance = Math.max(0, Math.floor(Number(body.advance ?? 0)));
      this.offset += advance;
      this.fake.advanceClock(advance);
      const settled = await this.pools().settleDue();
      return sendJson(res, 200, { now: this.fake.clock, offset: this.offset, settled });
    }
    return false;
  }
}

class RpcError extends Error {
  code: number;
  data?: unknown;
  constructor(code: number, message: string, data?: unknown) {
    super(message);
    this.code = code;
    this.data = data;
  }
}
