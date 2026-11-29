// The wallet rail's devnet USDC test mint (P7, T-173): an SPL mint with USDC's 6 decimals whose
// mint authority is the deployer, so testers can be given test USDC. The program checks buy_item's
// mint against USDC_MINT, which it takes at build time from NOONFALL_USDC_MINT, so the mint comes
// first: make it, then build with NOONFALL_USDC_MINT=<mint>, then deploy, then run the server with
// the same variable. The mint's address keypair is a file the caller made (solana-keygen new);
// nothing here writes a key.
import { PublicKey, SystemProgram, TransactionInstruction, type Keypair } from "@solana/web3.js";
import { TOKEN_PROGRAM_ID } from "../src/chain/layout.ts";

export const MINT_SIZE = 82;
export const USDC_DECIMALS = 6;

/** SPL Token InitializeMint2 (20): decimals, mint authority, and a freeze authority (none here). */
export function initializeMint2Ix(mint: PublicKey, decimals: number, mintAuthority: PublicKey): TransactionInstruction {
  const data = Buffer.alloc(1 + 1 + 32 + 1 + 32);
  data[0] = 20;
  data[1] = decimals;
  mintAuthority.toBuffer().copy(data, 2);
  data[34] = 0;                        // COption::None: no freeze authority
  return new TransactionInstruction({ programId: TOKEN_PROGRAM_ID, keys: [{ pubkey: mint, isSigner: false, isWritable: true }], data });
}

/**
 * Creates the test mint once: an existing account at the mint's address is reused, whoever made it.
 * `send` signs with the payer and the mint keypair.
 */
export async function ensureUsdcTestMint(
  payer: PublicKey,
  mint: Keypair,
  rent: (size: number) => Promise<number>,
  exists: (address: PublicKey) => Promise<boolean>,
  send: (instructions: TransactionInstruction[], signers: Keypair[]) => Promise<string>,
): Promise<{ mint: PublicKey; signature?: string }> {
  if (await exists(mint.publicKey)) return { mint: mint.publicKey };
  const signature = await send([
    SystemProgram.createAccount({ fromPubkey: payer, newAccountPubkey: mint.publicKey, lamports: await rent(MINT_SIZE), space: MINT_SIZE, programId: TOKEN_PROGRAM_ID }),
    initializeMint2Ix(mint.publicKey, USDC_DECIMALS, payer),
  ], [mint]);
  return { mint: mint.publicKey, signature };
}
