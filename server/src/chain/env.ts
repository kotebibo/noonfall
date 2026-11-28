// Where the server finds its cluster, program and authority key. All from the environment, so
// no key is ever in the repository:
//
//   NOONFALL_RPC_URL             the cluster's RPC (http://127.0.0.1:8899 for a local validator).
//                                Unset: the chain routes and hooks answer 503 and nothing is sent.
//   NOONFALL_PROGRAM_ID          the program; default the address in target/idl/noonfall.json
//   NOONFALL_AUTHORITY_KEYPAIR   path to the authority's keypair file (a JSON array of 64 bytes)
//   NOONFALL_AUTHORITY_SECRET    or the same JSON array itself (for a host's secret store)
//   NOONFALL_CRANK=0             do not run the 10-second reveal sweep in this process
//
// Mainnet is refused outright: the slice runs on devnet and local validators only.

import { readFileSync } from "node:fs";
import { Keypair, PublicKey } from "@solana/web3.js";
import { clusterOf } from "./adapter.ts";

export const IDL_PATH = new URL("../../../target/idl/noonfall.json", import.meta.url);

export interface ChainEnv {
  rpcUrl: string;
  cluster: string;
  programId: PublicKey;
  authority: Keypair;
  crank: boolean;
}

/** The program address the committed IDL names. */
export function idlProgramId(): PublicKey {
  const idl = JSON.parse(readFileSync(IDL_PATH, "utf8")) as { address: string };
  return new PublicKey(idl.address);
}

export function readKeypair(text: string): Keypair {
  const bytes = JSON.parse(text) as unknown;
  if (!Array.isArray(bytes) || bytes.length !== 64 || !bytes.every((b) => Number.isInteger(b) && b >= 0 && b <= 255)) {
    throw new Error("a keypair is a JSON array of 64 bytes");
  }
  return Keypair.fromSecretKey(Uint8Array.from(bytes as number[]));
}

/** The chain settings, or undefined when no RPC is configured. Throws on a half-done setup. */
export function chainEnv(env: NodeJS.ProcessEnv = process.env): ChainEnv | undefined {
  const rpcUrl = env.NOONFALL_RPC_URL;
  if (!rpcUrl) return undefined;
  const cluster = clusterOf(rpcUrl);
  if (cluster === "mainnet") throw new Error("NOONFALL_RPC_URL points at mainnet; the server only runs on devnet and local clusters");
  const programId = env.NOONFALL_PROGRAM_ID ? new PublicKey(env.NOONFALL_PROGRAM_ID) : idlProgramId();
  let authority: Keypair;
  if (env.NOONFALL_AUTHORITY_SECRET) authority = readKeypair(env.NOONFALL_AUTHORITY_SECRET);
  else if (env.NOONFALL_AUTHORITY_KEYPAIR) authority = readKeypair(readFileSync(env.NOONFALL_AUTHORITY_KEYPAIR, "utf8"));
  else throw new Error("NOONFALL_RPC_URL is set but neither NOONFALL_AUTHORITY_KEYPAIR nor NOONFALL_AUTHORITY_SECRET is");
  return { rpcUrl, cluster, programId, authority, crank: env.NOONFALL_CRANK !== "0" };
}
