// The Bell's commitment and seed on chain (contracts C6 as amended for M2, C12; T-067).
//
// The net lane's seed scheduler (server/src/net/bells.ts, T-058) decides when: it commits
// SHA-256(bell seed) for the next Bells, no later than the ring of the Bell before, and reveals
// the seed at b × 1,800 + 1,800 s, once b's last rebuilt floor has closed. It calls the two
// hooks in hooks.ts, commitBell and revealBell, which land here. This file decides only how:
//
//   - each call is idempotent. A Bell already holding the same commitment (or the same seed)
//     answers with the signature that wrote it, read back from the chain, so a scheduler that
//     lost a reply after a restart never sends twice and never gives up a commit that landed;
//   - a call the program would refuse (the Bell has rung, the reveal is early, the seed is not
//     the committed one) is refused here first, with no fee spent;
//   - the authority pays: the Bell's rent at the commit, the fee at the reveal.

import { createHash } from "node:crypto";
import type { PublicKey } from "@solana/web3.js";
import { ChainTxError, isProgramError, type ChainAdapter } from "./adapter.ts";
import { ChainRefusal } from "./characters.ts";
import { closeBellIx, commitBellIx, revealBellIx } from "./instructions.ts";
import { BELL_REAP_BELLS, BELL_REVEAL_SECONDS, BELL_SECONDS, BELL_SIZE, bellAddress, decodeAccount, type Decoded } from "./layout.ts";

/** A decoded `Bell` account (C6 M2), field names as in the program. */
export interface BellAccount {
  version: number;
  bell_id: number;
  commitment: Buffer;
  seed: Buffer;
  committed_ts: bigint;
  revealed_ts: bigint;
  bump: number;
}

/** What the chain holds for one Bell, for routes and the scheduler's checks. */
export interface BellOnChain {
  bell: number;
  address: string;
  commitment: string;
  revealed: boolean;
  seed: string | null;
  committedTs: number;
  revealedTs: number | null;
}

const MAX_BELL = 0xffff_ffff;

function sha256(bytes: Uint8Array): Buffer {
  return createHash("sha256").update(bytes).digest();
}

function bellId(value: number): number {
  if (!Number.isInteger(value) || value < 0 || value > MAX_BELL) throw new ChainRefusal(400, `a Bell id is a u32, not ${value}`);
  return value;
}

function bytes32(value: Uint8Array, what: string): Buffer {
  if (!(value instanceof Uint8Array) || value.length !== 32) throw new ChainRefusal(400, `${what} is 32 bytes`);
  return Buffer.from(value);
}

/** Unix seconds when Bell b rings; commit_bell is refused from then on. */
export function ringTs(bell: number): number {
  return bell * BELL_SECONDS;
}

/** Unix seconds from which Bell b's seed may be revealed: the ring of b + 1. */
export function revealTs(bell: number): number {
  return ringTs(bell) + BELL_REVEAL_SECONDS;
}

export class BellService {
  readonly adapter: ChainAdapter;
  #log: (message: string) => void;
  #pending = new Map<string, { payload: Buffer; result: Promise<string> }>();

  constructor(adapter: ChainAdapter, options: { log?: (message: string) => void } = {}) {
    this.adapter = adapter;
    this.#log = options.log ?? ((message) => console.log(`chain: ${message}`));
  }

  address(bell: number): PublicKey {
    return bellAddress(this.adapter.programId, bellId(bell));
  }

  /** The Bell's account, or null before its commitment is on chain. */
  async account(bell: number): Promise<BellAccount | null> {
    const data = await this.adapter.getAccount(this.address(bell));
    return data ? (decodeAccount("Bell", data) as Decoded as BellAccount) : null;
  }

  /** The Bell as the chain holds it, or null before its commitment. */
  async onChain(bell: number): Promise<BellOnChain | null> {
    const a = await this.account(bell);
    if (!a) return null;
    const revealed = a.revealed_ts !== 0n;
    return {
      bell: a.bell_id,
      address: this.address(bell).toBase58(),
      commitment: a.commitment.toString("hex"),
      revealed,
      seed: revealed ? a.seed.toString("hex") : null,
      committedTs: Number(a.committed_ts),
      revealedTs: revealed ? Number(a.revealed_ts) : null,
    };
  }

  #once(key: string, payload: Buffer, run: () => Promise<string>): Promise<string> {
    const running = this.#pending.get(key);
    if (running) {
      if (running.payload.equals(payload)) return running.result;
      // A different request must check the account after the current attempt finishes.
      return running.result.catch(() => undefined).then(() => this.#once(key, payload, run));
    }
    const result = run().finally(() => this.#pending.delete(key));
    this.#pending.set(key, { payload, result });
    return result;
  }

  /** The signature of the transaction that created (oldest) or last wrote (newest) the Bell account. */
  async #signature(bell: number, which: "oldest" | "newest"): Promise<string> {
    const list = (await this.adapter.signatures(this.address(bell), { limit: 1_000 })).filter((s) => !s.failed);
    const found = which === "newest" ? list[0] : list[list.length - 1];
    if (!found) throw new ChainRefusal(503, `Bell ${bell}: its account exists but no transaction lists it yet`);
    return found.signature;
  }

  /**
   * `commit_bell` (C6 M2): resolves with the signature. A Bell that already holds this commitment
   * answers with the signature that put it there; another commitment is refused (409).
   */
  commit(bell: number, commitment: Uint8Array): Promise<string> {
    const b = bellId(bell);
    const hash = bytes32(commitment, "a commitment");
    return this.#once(`commit:${b}`, hash, async () => {
      const existing = await this.account(b);
      if (existing) {
        if (!existing.commitment.equals(hash)) throw new ChainRefusal(409, `Bell ${b} already holds another commitment (${existing.commitment.toString("hex")})`);
        return this.#signature(b, "oldest");
      }
      const now = await this.adapter.now();
      if (now >= ringTs(b)) throw new ChainRefusal(409, `Bell ${b} rang at ${ringTs(b)}: its commitment can no longer be posted (BellStarted)`);
      try {
        const signature = await this.adapter.send([commitBellIx(this.adapter.programId, this.adapter.authority, b, hash)]);
        this.#log(`bell ${b}: committed ${hash.toString("hex")} (${signature})`);
        return signature;
      } catch (err) {
        // A commit sent elsewhere may have landed first: the same commitment is a success.
        const after = await this.account(b).catch(() => null);
        if (after?.commitment.equals(hash)) return this.#signature(b, "oldest");
        throw refusal(err, `commit_bell for Bell ${b}`);
      }
    });
  }

  /**
   * `reveal_bell` (C6 M2): resolves with the signature. The Bell must be committed on chain; a
   * Bell already revealed answers with the reveal's signature. A seed whose SHA-256 is not the
   * commitment, or a reveal before the ring of the next Bell, is refused before it is sent.
   */
  reveal(bell: number, seed: Uint8Array): Promise<string> {
    const b = bellId(bell);
    const secret = bytes32(seed, "a seed");
    return this.#once(`reveal:${b}`, secret, async () => {
      const existing = await this.account(b);
      if (!existing) throw new ChainRefusal(409, `Bell ${b} has no commitment on chain to reveal against`);
      if (existing.revealed_ts !== 0n) {
        if (!existing.seed.equals(secret)) throw new ChainRefusal(409, `Bell ${b} was revealed with another seed`);
        return this.#signature(b, "newest");
      }
      if (!sha256(secret).equals(existing.commitment)) throw new ChainRefusal(400, `Bell ${b}: SHA-256 of this seed is not the commitment on chain (BellSeedMismatch)`);
      const now = await this.adapter.now();
      if (now < revealTs(b)) throw new ChainRefusal(409, `Bell ${b}'s seed is revealed from ${revealTs(b)}, not at ${now} (TooEarlyToReveal)`);
      try {
        const signature = await this.adapter.send([revealBellIx(this.adapter.programId, this.adapter.authority, b, secret)]);
        this.#log(`bell ${b}: revealed (${signature})`);
        return signature;
      } catch (err) {
        if (isProgramError(err, "AlreadyRevealed")) return this.#signature(b, "newest");
        throw refusal(err, `reveal_bell for Bell ${b}`);
      }
    });
  }
}

/** One season's reaping (P7): the Bells closed, with their signatures, and those kept. */
export interface ReapResult {
  closed: { bell: number; signature: string }[];
  kept: number;
}

/**
 * The season's Bell reaping (P7, chain T-172's close_bell): sends close_bell for every Bell that
 * is revealed and at least BELL_REAP_BELLS Bells old, one by one, and keeps the rest. The seeds
 * stay verifiable: GET /api/bells/:id derives each from the server's secret, and BellClosed logs
 * it on chain. A rerun finds nothing left to close; a Bell another run closed first is skipped.
 */
export async function reapBells(bells: BellService, features: { walletRail?: boolean }): Promise<ReapResult> {
  if (!features.walletRail) throw new ChainRefusal(503, "this build of the program has no close_bell (P7)");
  const adapter = bells.adapter;
  const now = await adapter.now();
  const current = Math.floor(now / BELL_SECONDS);
  const accounts = await adapter.programAccounts(BELL_SIZE, []);
  const due: number[] = [];
  let kept = 0;
  for (const a of accounts) {
    let bell: BellAccount;
    try {
      bell = decodeAccount("Bell", a.data) as Decoded as BellAccount;
    } catch {
      continue;                          // another account of the same size
    }
    if (bell.revealed_ts !== 0n && bell.bell_id + BELL_REAP_BELLS <= current) due.push(bell.bell_id);
    else kept += 1;
  }
  due.sort((x, y) => x - y);
  const closed: ReapResult["closed"] = [];
  for (const b of due) {
    try {
      closed.push({ bell: b, signature: await adapter.send([closeBellIx(adapter.programId, adapter.authority, b)]) });
    } catch (err) {
      if (!(await bells.account(b).catch(() => null))) continue;   // closed meanwhile: nothing to do
      throw refusal(err, `close_bell for Bell ${b}`);
    }
  }
  return { closed, kept };
}

function refusal(err: unknown, what: string): ChainRefusal {
  if (err instanceof ChainRefusal) return err;
  if (err instanceof ChainTxError && err.errorName) return new ChainRefusal(409, `${what}: the program refused it (${err.errorName})`);
  return new ChainRefusal(503, `${what}: the chain could not be reached (${(err as Error).message})`);
}
