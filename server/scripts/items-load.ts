// Items at scale (T-178): mints N item assets through record_descent, eight finds a record (C11's
// most), and measures what pricing needs: the transactions and their serialized size against the
// 1,232-byte packet, the lamports each mint takes from the purse (its rent), and the purse to
// suggest for a number of mints. On the fake (default) the rent is the fake's provisional figure
// and there are no compute units; against the real program (a local validator or devnet with the
// deploy, T-011) run the same records through Web3Adapter with NOONFALL_COST_LOG=1 and read the
// compute units from its costReport().
//
//   node server/scripts/items-load.ts [--items 1000]
import { parseArgs } from "node:util";
import { Keypair, Transaction } from "@solana/web3.js";
import { FakeChain } from "../src/chain/fake.ts";
import { createItemCollectionIx, recordDescentIx } from "../src/chain/instructions.ts";
import { IDL_FEATURES, characterAddress, purseAddress, walletRecordAddress, zeroAccount, type Decoded } from "../src/chain/layout.ts";

export const PACKET_BYTES = 1_232;
/** One ItemRef of each C16 kind (equipment, relic, riftkey, phial, regalia, lordstone), as the item tests use them. */
const KINDS = [
  { kind: 1, number: 42, pattern: 3, tier: 2 },
  { kind: 2, number: 9311, pattern: 0, tier: 4 },
  { kind: 3, number: 255, pattern: 0, tier: 0 },
  { kind: 4, number: 65535, pattern: 13, tier: 0 },
  { kind: 5, number: 255, pattern: 0, tier: 0 },
  { kind: 6, number: 10, pattern: 0, tier: 0 },
];

export interface ItemsLoadReport {
  items: number;
  records: number;
  transactions: number;
  largestTransactionBytes: number;
  overPacket: number;
  lamportsPerItem: number;
  purseFor: Record<string, number>;
}

/** Mints `items` assets on a fake chain, eight a record, and reports the numbers. */
export async function itemsLoad(items: number): Promise<ItemsLoadReport> {
  const features = { ...IDL_FEATURES, coreAsset: true, m3: true };
  const fake = new FakeChain({ features });
  await fake.send([createItemCollectionIx(fake.programId, fake.authority)]);
  let minted = 0;
  let records = 0;
  let transactions = 0;
  let largest = 0;
  let over = 0;
  let spent = 0n;
  while (minted < items) {
    const n = Math.min(8, items - minted);
    const owner = Keypair.generate().publicKey;
    const asset = Keypair.generate().publicKey;
    const address = characterAddress(fake.programId, asset);
    fake.write("Character", address, { ...zeroAccount("Character"), asset, owner, state: 3, level: 1, descent_id: 1n });
    fake.write("WalletRecord", walletRecordAddress(fake.programId, owner), { ...zeroAccount("WalletRecord"), wallet: owner, living: asset });
    const purse = purseAddress(fake.programId, owner);
    fake.airdrop(purse, 1_000_000_000n);
    const before = await fake.balance(purse);
    const finds: Decoded[] = Array.from({ length: n }, (_, i) => ({ action: 1, item: KINDS[i % KINDS.length], descents: 0, place: 0, name: `Find ${minted + i}` }));
    const record: Decoded = { descent_id: 1n, input_hash: Buffer.alloc(32), xp_gained: 0, level: 1, first_kills: [], essences: [], bells: 0, floor: 1, death: null, items: finds };
    const ix = recordDescentIx(fake.programId, fake.authority, asset, owner, record, undefined, features, 0);
    const tx = new Transaction({ feePayer: fake.authority, recentBlockhash: await fake.recentBlockhash() }).add(ix);
    tx.sign(fake.authorityKeypair);
    let bytes = 0;
    try {
      bytes = tx.serialize().length;
    } catch {
      bytes = Number.POSITIVE_INFINITY;           // web3.js refuses a transaction over the packet
    }
    largest = Math.max(largest, Number.isFinite(bytes) ? bytes : PACKET_BYTES + 1);
    if (!Number.isFinite(bytes) || bytes > PACKET_BYTES) over += 1;
    await fake.send([ix]);
    transactions += 1;
    records += 1;
    spent += before - await fake.balance(purse);
    minted += n;
  }
  const perItem = Number(spent / BigInt(minted));
  return {
    items: minted, records, transactions, largestTransactionBytes: largest, overPacket: over, lamportsPerItem: perItem,
    purseFor: Object.fromEntries([1, 7, 8].map((k) => [`${k} mints`, perItem * k])),
  };
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const { values } = parseArgs({ options: { items: { type: "string", default: "1000" } } });
  const report = await itemsLoad(Number(values.items));
  console.log(JSON.stringify(report, null, 1));
}
