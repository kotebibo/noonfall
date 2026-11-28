// Writes the deal test vectors (contract C10) from the TypeScript port of the deal:
//
//   node server/scripts/deal-vectors.ts            writes server/test/chain/vectors/deal.json
//   node server/scripts/deal-vectors.ts --check    fails if the file differs from a fresh run
//
// "cases" go the whole way from a roll: an owner (a public test key made from a fixed 32-byte
// seed), its first asset address, a slot hash, the creation seed and the deal. The LiteSVM tests
// roll and reveal each one on chain. There are four of every race. "seeds" are 200 creation seeds
// and their deals in the account's numbers, the size of the Margin Rule test's sample.
//
// The file is the chain lane's copy; docs/vectors/deal.json (the sim lane's folder, named by C6
// and C10) is meant to be the same bytes.

import { createHash, createPrivateKey, createPublicKey } from "node:crypto";
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { base58Decode, base58Encode, creationSeed, dealCharacter, dealNumbers, loadTables } from "../src/chain/deal.ts";

const OUT = fileURLToPath(new URL("../test/chain/vectors/deal.json", import.meta.url));
/** declare_id! in programs/noonfall/src/lib.rs. */
export const PROGRAM_ID = "7em2fD2i3AXCf7Ed3tPe4iKnNi8HvFgfKL6T4ZgyjJ46";

const sha256 = (...parts: Uint8Array[]): Buffer => {
  const h = createHash("sha256");
  for (const p of parts) h.update(p);
  return h.digest();
};
const u32le = (n: number): Buffer => {
  const b = Buffer.alloc(4);
  b.writeUInt32LE(n);
  return b;
};

/** The ed25519 public key of a 32-byte secret seed. */
export function publicKeyOfSeed(seed: Uint8Array): Buffer {
  const pkcs8 = Buffer.concat([Buffer.from("302e020100300506032b657004220420", "hex"), seed]);
  const spki = createPublicKey(createPrivateKey({ key: pkcs8, format: "der", type: "pkcs8" })).export({ format: "der", type: "spki" });
  return Buffer.from(spki.subarray(spki.length - 32));
}

const P = (1n << 255n) - 19n;
const modpow = (base: bigint, exp: bigint): bigint => {
  let result = 1n;
  base %= P;
  while (exp > 0n) {
    if (exp & 1n) result = (result * base) % P;
    base = (base * base) % P;
    exp >>= 1n;
  }
  return result;
};
const D = (((-121665n * modpow(121666n, P - 2n)) % P) + P) % P;

/** Whether 32 bytes decompress to an ed25519 point (what create_program_address refuses). */
export function onCurve(bytes: Uint8Array): boolean {
  let y = 0n;
  for (let i = 31; i >= 0; i--) y = (y << 8n) | BigInt(i === 31 ? bytes[i] & 0x7f : bytes[i]);
  y %= P;
  const yy = (y * y) % P;
  const u = (yy - 1n + P) % P;
  const v = (D * yy + 1n) % P;
  const ratio = (u * modpow(v, P - 2n)) % P;
  if (ratio === 0n) return true;
  return modpow(ratio, (P - 1n) / 2n) === 1n;
}

/** Pubkey::find_program_address. */
export function findProgramAddress(seeds: Uint8Array[], programId: Uint8Array): Buffer {
  for (let bump = 255; bump >= 0; bump--) {
    const h = sha256(...seeds, Uint8Array.of(bump), programId, Buffer.from("ProgramDerivedAddress"));
    if (!onCurve(h)) return h;
  }
  throw new Error("no program address");
}

export function buildVectors(): string {
  const tables = loadTables();
  const program = base58Decode(PROGRAM_ID);
  const perRace = new Map<string, number>();
  const cases: string[] = [];
  for (let i = 0; cases.length < 4 * tables.races.length; i++) {
    const ownerSeed = sha256(Buffer.from("noonfall-vector-owner"), u32le(i));
    const owner = publicKeyOfSeed(ownerSeed);
    const asset = findProgramAddress([Buffer.from("asset"), owner, u32le(0)], program);
    const slotHash = sha256(Buffer.from("noonfall-vector-slot"), u32le(i));
    const seed = creationSeed(asset, slotHash);
    const deal = dealCharacter(seed, tables);
    if ((perRace.get(deal.race) ?? 0) >= 4) continue;
    perRace.set(deal.race, (perRace.get(deal.race) ?? 0) + 1);
    cases.push(
      JSON.stringify({
        i,
        ownerSeed: ownerSeed.toString("hex"),
        owner: base58Encode(owner),
        index: 0,
        asset: base58Encode(asset),
        slotHash: slotHash.toString("hex"),
        creationSeed: seed.toString("hex"),
        deal,
        account: dealNumbers(deal, tables),
      }),
    );
  }
  const seeds: string[] = [];
  for (let i = 0; i < 200; i++) {
    const seed = sha256(Buffer.from("noonfall-vector-seed"), u32le(i));
    const n = dealNumbers(dealCharacter(seed, tables), tables);
    seeds.push(JSON.stringify([seed.toString("hex"), n.race, n.attuned, n.warded, n.zone, n.stats]));
  }
  return [
    "{",
    `  "about": "Deal test vectors (contract C10), written by server/scripts/deal-vectors.ts from server/src/chain/deal.ts. Each case: owner = the ed25519 key of ownerSeed (a public test key), asset = PDA ['asset', owner, index u32] of program, creationSeed = SHA-256('noonfall-create' + asset + slotHash), then the deal. Streams race, deal and zone: d = SHA-256(creationSeed + name), PCG32 seeded with state d[0..8] and selector d[8..16], both u64 LE. 'seeds' rows: [creationSeed, race, attuned, warded, zone, the 37 sub-stats in index order].",`,
    `  "program": "${PROGRAM_ID}",`,
    `  "cases": [`,
    cases.map((c) => `    ${c}`).join(",\n"),
    `  ],`,
    `  "seeds": [`,
    seeds.map((s) => `    ${s}`).join(",\n"),
    `  ]`,
    "}",
    "",
  ].join("\n");
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const text = buildVectors();
  if (process.argv.includes("--check")) {
    if (readFileSync(OUT, "utf8") !== text) {
      console.error(`${OUT} differs from a fresh run of the TypeScript deal`);
      process.exit(1);
    }
    console.log(`${OUT} is up to date`);
  } else {
    writeFileSync(OUT, text);
    console.log(`wrote ${OUT}`);
  }
}
