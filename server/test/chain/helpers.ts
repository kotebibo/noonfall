// Shared by the chain tests: a fake chain with the character service on it, a wallet that signs
// what the server builds, characters at any state, and HTTP through the real hooks.

import { createServer, type IncomingMessage, type ServerResponse } from "node:http";
import type { AddressInfo } from "node:net";
import { Keypair, PublicKey, Transaction } from "@solana/web3.js";
import type { CharacterService } from "../../src/chain/characters.ts";
import { FakeChain } from "../../src/chain/fake.ts";
import { handleCharacterRequest, handleLordRequest, handlePoolRequest, useChain } from "../../src/chain/hooks.ts";
import { characterAddress, type Decoded, type ProgramFeatures } from "../../src/chain/layout.ts";
import { signInText } from "../../src/chain/sessions.ts";
import { base58 } from "../../src/chain/adapter.ts";
import { createPrivateKey, randomBytes, sign } from "node:crypto";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

export interface World {
  fake: FakeChain;
  svc: CharacterService;
  logs: string[];
}

/** A fake chain running the committed IDL's build of the program, or the build given. */
export function world(features?: ProgramFeatures): World {
  const fake = new FakeChain({ features });
  const logs: string[] = [];
  const stateFile = join(mkdtempSync(join(tmpdir(), "noonfall-chain-")), "pools.json");
  const svc = useChain(fake, { revealWaitMs: 0, log: (m) => logs.push(m), pools: { stateFile, secret: Buffer.from("test pool secret") } })!;
  return { fake, svc, logs };
}

export function funded(fake: FakeChain, lamports = 2_000_000_000n): Keypair {
  const kp = Keypair.generate();
  fake.airdrop(kp.publicKey, lamports);
  return kp;
}

/** What the browser wallet does with a transaction the server built: sign it and send it. */
export async function signAndSend(fake: FakeChain, base64: string, signer: Keypair): Promise<string> {
  const tx = Transaction.from(Buffer.from(base64, "base64"));
  tx.partialSign(signer);
  return fake.sendRaw(tx.serialize());
}

/** Rolls, reveals and (unless stopped earlier) chooses a class. Returns the asset. */
export async function character(w: World, owner: Keypair, until: "rolled" | "dealt" | "alive" = "alive", cls = "vanguard", name = "Brannoc"): Promise<string> {
  const { transaction, asset } = await w.svc.rollTransaction(owner.publicKey.toBase58());
  await signAndSend(w.fake, transaction, owner);
  if (until === "rolled") return asset;
  w.fake.advanceSlots(3);
  const revealed = await w.svc.reveal(asset);
  if (revealed.state !== "dealt") throw new Error(`the reveal did not deal: ${JSON.stringify(revealed)}`);
  if (until === "dealt") return asset;
  const { transaction: classTx } = await w.svc.classTransaction(asset, { class: cls, name, look: 1 });
  await signAndSend(w.fake, classTx, owner);
  return asset;
}

/** Rewrites fields of a character account directly (a level-2 character without playing a run). */
export function patch(fake: FakeChain, asset: string, fields: Decoded): void {
  const address = characterAddress(fake.programId, new PublicKey(asset));
  const account = fake.read("Character", address)!;
  fake.write("Character", address, { ...account, ...fields });
}

/** A level-2 character with 30 bp unspent and two band-I essences, as after a Lantern Caves descent. */
export function levelTwo(fake: FakeChain, asset: string): void {
  const address = characterAddress(fake.programId, new PublicKey(asset));
  const account = fake.read("Character", address)!;
  const essences = account.essences.map((e: Decoded) => ({ ...e }));
  essences[0] = { id: 1, grade: 9, rated: 9, colour: 5 }; // goblin, green
  essences[1] = { id: 3, grade: 9, rated: 9, colour: 1 }; // razorhound, red
  const kills = Buffer.alloc(64);
  for (const n of [2, 3, 4]) kills[n >> 3] |= 1 << (n & 7); // goblin, goblin_slinger, razorhound
  fake.write("Character", address, { ...account, level: 2, xp: 3, training_unspent: 30, essences, first_kills: kills, descents: 1, deepest_floor: 1, bells_entered: 1 });
}

/** A signed C5 sign-in body for a keypair. */
export function signIn(kp: Keypair, issued = Math.floor(Date.now() / 1000), nonce = randomBytes(16).toString("hex")): { wallet: string; message: string; signature: string } {
  const wallet = kp.publicKey.toBase58();
  const message = signInText(wallet, issued, nonce);
  const key = createPrivateKey({ key: Buffer.concat([Buffer.from("302e020100300506032b657004220420", "hex"), Buffer.from(kp.secretKey.slice(0, 32))]), format: "der", type: "pkcs8" });
  return { wallet, message, signature: base58(sign(null, Buffer.from(message, "utf8"), key)) };
}

export interface Reply {
  status: number;
  headers: Headers;
  body: any;
  bytes: Buffer;
}

/** Serves the chain routes the way index.ts does, for the length of `fn`. */
export async function withServer<T>(fn: (call: (method: string, path: string, body?: unknown, headers?: Record<string, string>) => Promise<Reply>) => Promise<T>): Promise<T> {
  const server = createServer(async (req: IncomingMessage, res: ServerResponse) => {
    const url = new URL(req.url ?? "/", "http://localhost");
    const parts = url.pathname.split("/").filter(Boolean);
    const handled = parts[1] === "pools" ? await handlePoolRequest(req, res, url) : parts[1] === "lords" ? await handleLordRequest(req, res, url) : await handleCharacterRequest(req, res, url);
    if (!handled) {
      res.writeHead(404, { "content-type": "application/json" });
      res.end('{"error":"not found"}');
    }
  });
  await new Promise<void>((resolve) => server.listen(0, "127.0.0.1", resolve));
  const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
  try {
    return await fn(async (method, path, body, headers = {}) => {
      const response = await fetch(base + path, {
        method,
        headers: body === undefined ? headers : { "content-type": "application/json", ...headers },
        body: body === undefined ? undefined : JSON.stringify(body),
      });
      const bytes = Buffer.from(await response.arrayBuffer());
      const type = response.headers.get("content-type") ?? "";
      return { status: response.status, headers: response.headers, bytes, body: type.includes("json") ? JSON.parse(bytes.toString("utf8")) : undefined };
    });
  } finally {
    server.closeAllConnections();
    server.close();
  }
}

export const runId = (n = 1): string => n.toString(16).padStart(16, "0").replace(/^0/, "a");
