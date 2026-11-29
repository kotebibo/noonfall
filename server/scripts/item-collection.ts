import { PublicKey, type TransactionInstruction } from "@solana/web3.js";
import { createItemCollectionIx } from "../src/chain/instructions.ts";
import { itemsCollectionAddress } from "../src/chain/layout.ts";

/** Create the Core collection once after Config has been initialised. */
export async function ensureItemCollection(
  programId: PublicKey,
  authority: PublicKey,
  exists: (address: PublicKey) => Promise<boolean>,
  send: (instruction: TransactionInstruction) => Promise<string>,
): Promise<{ address: PublicKey; signature?: string }> {
  const address = itemsCollectionAddress(programId);
  if (await exists(address)) return { address };
  const signature = await send(createItemCollectionIx(programId, authority));
  return { address, signature };
}
