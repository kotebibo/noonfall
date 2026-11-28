// Sessions (contract C5): proof that a caller holds a wallet, for the room routes. The wallet
// signs (ed25519 signMessage) exactly the sign-in text below; the server checks the signature,
// that `issued` is within 300 s of its clock and that the nonce is new, and hands back a random
// session that lasts 12 hours. Sessions live in memory: after a restart a player signs in again.

import { createPublicKey, randomBytes, verify } from "node:crypto";
import type { IncomingMessage } from "node:http";
import { fromBase58 } from "./adapter.ts";
import { parseKey } from "./layout.ts";

export const SESSION_SECONDS = 12 * 60 * 60;
export const ISSUED_WINDOW_SECONDS = 300;
const SPKI_PREFIX = Buffer.from("302a300506032b6570032100", "hex");
const SIGN_IN = /^Noonfall sign-in\nwallet: ([1-9A-HJ-NP-Za-km-z]{32,44})\nissued: (\d{1,12})\nnonce: ([0-9a-f]{32})$/;

/** The exact text a wallet signs to sign in. */
export function signInText(wallet: string, issued: number, nonce: string): string {
  return `Noonfall sign-in\nwallet: ${wallet}\nissued: ${issued}\nnonce: ${nonce}`;
}

/** True when `signature` (base58) is the ed25519 signature of `message` by `wallet` (base58). */
export function verifyWalletSignature(wallet: string, message: string, signature: string): boolean {
  const key = parseKey(wallet);
  const sig = fromBase58(signature);
  if (!key || !sig || sig.length !== 64) return false;
  try {
    const publicKey = createPublicKey({ key: Buffer.concat([SPKI_PREFIX, key.toBuffer()]), format: "der", type: "spki" });
    return verify(null, Buffer.from(message, "utf8"), publicKey, sig);
  } catch {
    return false;
  }
}

export class SessionError extends Error {
  status = 401;
}

export interface Session {
  session: string;
  wallet: string;
  expires: number;
}

export class Sessions {
  #sessions = new Map<string, Session>();
  /** Nonces seen, with when they may be forgotten (once their sign-in text could no longer pass). */
  #nonces = new Map<string, number>();
  #now: () => number;

  constructor(now: () => number = () => Math.floor(Date.now() / 1000)) {
    this.#now = now;
  }

  /** Checks a sign-in and opens a session; throws SessionError (401) when it does not pass. */
  open(body: { wallet?: unknown; message?: unknown; signature?: unknown }): Session {
    const { wallet, message, signature } = body;
    if (typeof wallet !== "string" || typeof message !== "string" || typeof signature !== "string") throw new SessionError("wallet, message and signature are required");
    const m = SIGN_IN.exec(message);
    if (!m) throw new SessionError("the message is not the Noonfall sign-in text");
    if (m[1] !== wallet) throw new SessionError("the message names another wallet");
    const now = this.#now();
    const issued = Number(m[2]);
    if (Math.abs(now - issued) > ISSUED_WINDOW_SECONDS) throw new SessionError("the sign-in was issued too long ago or in the future; check the clock");
    this.#forget(now);
    if (this.#nonces.has(m[3])) throw new SessionError("this sign-in was used already");
    if (!verifyWalletSignature(wallet, message, signature)) throw new SessionError("the signature does not match the wallet");
    this.#nonces.set(m[3], issued + ISSUED_WINDOW_SECONDS + 1);
    const session: Session = { session: randomBytes(32).toString("hex"), wallet, expires: now + SESSION_SECONDS };
    this.#sessions.set(session.session, session);
    return session;
  }

  /** The wallet of a live session, or undefined. */
  wallet(token: string | undefined): string | undefined {
    if (!token || !/^[0-9a-f]{64}$/.test(token)) return undefined;
    const session = this.#sessions.get(token);
    if (!session) return undefined;
    if (session.expires <= this.#now()) {
      this.#sessions.delete(token);
      return undefined;
    }
    return session.wallet;
  }

  /** The wallet of the request's `authorization: Bearer <session>`, or undefined. */
  walletOf(req: IncomingMessage): string | undefined {
    const header = req.headers.authorization;
    const match = typeof header === "string" ? /^Bearer\s+([0-9a-f]{64})$/i.exec(header.trim()) : null;
    return this.wallet(match?.[1]?.toLowerCase());
  }

  #forget(now: number): void {
    for (const [nonce, until] of this.#nonces) if (until < now) this.#nonces.delete(nonce);
    for (const [token, session] of this.#sessions) if (session.expires <= now) this.#sessions.delete(token);
  }
}
